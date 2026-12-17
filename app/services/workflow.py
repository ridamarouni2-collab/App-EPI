"""Circuit de validation des bons et RÈGLES DE BLOCAGE.

Toutes les règles métier sont ici, à un seul endroit : les pages web, le poste
de garde et les tests utilisent les mêmes fonctions.

Circuit :
    Brouillon → Validé HSE → Validé magasin → Sortie confirmée → Clôturé
    (refus : retour en Brouillon avec motif ; annulation : HSE uniquement)
"""
from dataclasses import dataclass
from datetime import date, datetime, timedelta

from sqlalchemy.orm import Session

from app.config import HEURES_BON_BLOQUE
from app.services.vehicules import verifier as verifier_vehicule
from app.models import ROLES_SIGNATURE, BonSortie, Historique, Signature, Utilisateur, maintenant

BROUILLON = "BROUILLON"
VALIDE_HSE = "VALIDE_HSE"
VALIDE_MAGASIN = "VALIDE_MAGASIN"
SORTIE_CONFIRMEE = "SORTIE_CONFIRMEE"
CLOTURE = "CLOTURE"
ANNULE = "ANNULE"

STATUTS = {
    BROUILLON: "Brouillon",
    VALIDE_HSE: "Validé HSE",
    VALIDE_MAGASIN: "Validé magasin",
    SORTIE_CONFIRMEE: "Sortie confirmée",
    CLOTURE: "Clôturé",
    ANNULE: "Annulé",
}
STATUTS_EN_COURS = (BROUILLON, VALIDE_HSE, VALIDE_MAGASIN)
STATUTS_SORTIS = (SORTIE_CONFIRMEE, CLOTURE)

# Actions possibles : (libellé, rôles autorisés, statuts de départ, statut d'arrivée)
ACTIONS = {
    "valider_hse": ("Valider (HSE)", {"HSE"}, {BROUILLON}, VALIDE_HSE),
    "valider_magasin": ("Valider (magasin)", {"MAGASIN", "HSE"}, {VALIDE_HSE}, VALIDE_MAGASIN),
    "confirmer_sortie": ("Confirmer la sortie", {"GARDE", "HSE"}, {VALIDE_MAGASIN}, SORTIE_CONFIRMEE),
    "cloturer": ("Clôturer", {"HSE"}, {SORTIE_CONFIRMEE}, CLOTURE),
    "refuser": ("Refuser (retour en brouillon)", {"HSE", "MAGASIN", "GARDE"},
                {VALIDE_HSE, VALIDE_MAGASIN}, BROUILLON),
    "annuler": ("Annuler le bon", {"HSE"}, {BROUILLON, VALIDE_HSE, VALIDE_MAGASIN}, ANNULE),
}

# Signatures exigées par chaque action (enregistrées au moment de l'action)
SIGNATURES_ACTION = {
    "valider_hse": ["HSE"],
    "valider_magasin": ["MAGASIN"],
    "confirmer_sortie": ["GARDE", "CHAUFFEUR"],
}


class BlocageError(Exception):
    """Levée quand une action est refusée. `motifs` contient les raisons en français."""

    def __init__(self, motifs: list[str]):
        self.motifs = motifs
        super().__init__(" ; ".join(motifs))


@dataclass
class SignatureSaisie:
    role: str
    nom: str
    image_png: str
    utilisateur_id: int | None = None


def fmt_date(d: date | None) -> str:
    return d.strftime("%d/%m/%Y") if d else "—"


# --- Contrôles -----------------------------------------------------------------

def controles_dechets_dangereux(bon: BonSortie, jour: date | None = None) -> list[str]:
    """Règles spécifiques aux bons contenant au moins un déchet dangereux."""
    if not bon.contient_dangereux:
        return []
    jour = jour or date.today()
    motifs = []
    p = bon.prestataire
    if p is None:
        motifs.append("Déchet dangereux : aucun prestataire sélectionné.")
        return motifs
    if not p.autorise_dangereux:
        motifs.append(f"Déchet dangereux : le prestataire « {p.nom} » n'est pas autorisé pour les déchets dangereux.")
    if p.date_expiration_autorisation is None:
        motifs.append(f"Déchet dangereux : l'autorisation du prestataire « {p.nom} » n'a pas de date de validité.")
    elif p.date_expiration_autorisation < jour:
        motifs.append(f"Déchet dangereux : l'autorisation du prestataire « {p.nom} » a expiré le "
                      f"{fmt_date(p.date_expiration_autorisation)}.")
    if not (bon.num_bordereau_suivi or "").strip():
        motifs.append("Déchet dangereux : le n° de bordereau de suivi n'est pas saisi.")
    v = verifier_vehicule(bon)
    if v and v.etat != "ok":
        motifs.append(f"Déchet dangereux : {v.message}")
    return motifs


def controles_validation_hse(bon: BonSortie, jour: date | None = None) -> list[str]:
    """Contrôles avant le passage Brouillon → Validé HSE."""
    motifs = []
    if not bon.lignes:
        motifs.append("Aucun déchet n'est coché sur le bon.")
    for l in bon.lignes:
        if l.poids_kg is None or l.poids_kg <= 0:
            motifs.append(f"Poids manquant pour « {l.type_dechet.libelle} » (pesée obligatoire).")
    obligatoires = [
        (bon.service_id, "Service émetteur"),
        (bon.demandeur_nom, "Nom du demandeur"),
        (bon.prestataire_id, "Prestataire"),
        (bon.immatriculation, "Immatriculation du véhicule"),
        (bon.nom_chauffeur, "Nom du chauffeur"),
        (bon.destination_finale, "Destination finale"),
    ]
    for valeur, libelle in obligatoires:
        if not valeur:
            motifs.append(f"Champ obligatoire non rempli : {libelle}.")
    if bon.signature("DEMANDEUR") is None:
        motifs.append("La signature du demandeur est manquante.")
    motifs += controles_dechets_dangereux(bon, jour)
    return motifs


def controles_confirmation_garde(bon: BonSortie, jour: date | None = None) -> list[str]:
    """Contrôles au poste de garde. Les règles « déchets dangereux » sont
    vérifiées une deuxième fois (l'autorisation a pu expirer entre-temps)."""
    motifs = []
    if bon.statut == BROUILLON or bon.signature("HSE") is None:
        motifs.append("Sortie interdite : le bon n'a pas été validé par le HSE.")
    elif bon.statut == VALIDE_HSE:
        motifs.append("Sortie interdite : le bon n'a pas encore été validé par le magasin.")
    elif bon.statut != VALIDE_MAGASIN:
        motifs.append(f"Sortie impossible : le bon est au statut « {STATUTS.get(bon.statut)} ».")
    motifs += controles_dechets_dangereux(bon, jour)
    return motifs


def avertissements(bon: BonSortie, jour: date | None = None) -> list[str]:
    """Points d'attention non bloquants."""
    jour = jour or date.today()
    msgs = []
    p = bon.prestataire
    if p:
        acceptes = {t.id for t in p.types_acceptes}
        for l in bon.lignes:
            if acceptes and l.type_dechet_id not in acceptes:
                msgs.append(f"« {l.type_dechet.libelle} » ne figure pas dans les déchets acceptés par « {p.nom} ».")
        if not bon.contient_dangereux and p.date_expiration_autorisation and p.date_expiration_autorisation < jour:
            msgs.append(f"L'autorisation du prestataire « {p.nom} » a expiré le {fmt_date(p.date_expiration_autorisation)}.")
    return msgs


def motifs_blocage(bon: BonSortie, jour: date | None = None) -> list[str]:
    """Ce qui empêche le bon de passer à l'étape suivante (affichage, alertes)."""
    if bon.statut == BROUILLON:
        return controles_validation_hse(bon, jour)
    if bon.statut in (VALIDE_HSE, VALIDE_MAGASIN):
        return controles_dechets_dangereux(bon, jour)
    return []


def est_bloque_depuis_trop_longtemps(bon: BonSortie, a: datetime | None = None) -> bool:
    a = a or maintenant()
    return bon.statut in STATUTS_EN_COURS and bon.statut_depuis < a - timedelta(hours=HEURES_BON_BLOQUE)


# --- Droits ----------------------------------------------------------------------

def peut_voir(bon: BonSortie, user: Utilisateur) -> bool:
    if user.role == "DEMANDEUR":
        return bon.demandeur_id == user.id
    if user.role == "GARDE":
        return bon.statut in (VALIDE_MAGASIN, SORTIE_CONFIRMEE, CLOTURE)
    return True


def peut_modifier(bon: BonSortie, user: Utilisateur) -> bool:
    if bon.statut != BROUILLON:
        return False
    return user.role == "HSE" or (user.role == "DEMANDEUR" and bon.demandeur_id == user.id)


def peut_corriger(bon: BonSortie, user: Utilisateur) -> bool:
    """Correction d'un bon déjà sorti (erreur de pesée, de plaque…) : HSE uniquement, avec motif."""
    return user.role == "HSE" and bon.statut in STATUTS_SORTIS


def controles_correction(bon: BonSortie) -> list[str]:
    """Un bon déjà sorti doit rester complet après correction (sans re-contrôler les signatures)."""
    motifs = [m for m in controles_validation_hse(bon, bon.date_sortie) if "signature" not in m]
    if bon.date_sortie.year != bon.annee:
        motifs.append(f"La date doit rester en {bon.annee} : le n° {bon.numero} appartient à la numérotation {bon.annee}.")
    return motifs


def peut_signer_demandeur(bon: BonSortie, user: Utilisateur) -> bool:
    return peut_modifier(bon, user)


def actions_disponibles(bon: BonSortie, user: Utilisateur) -> list[str]:
    return [code for code, (_, roles, depart, _) in ACTIONS.items()
            if user.role in roles and bon.statut in depart]


# --- Exécution -------------------------------------------------------------------

def journaliser(db: Session, bon: BonSortie, user: Utilisateur | None, action: str,
                ancien: str = "", nouveau: str = "", commentaire: str = "") -> None:
    bon.historique.append(Historique(
        utilisateur_id=user.id if user else None,
        utilisateur_nom=user.nom if user else "",
        action=action, ancien_statut=ancien, nouveau_statut=nouveau,
        commentaire=commentaire or "", date_heure=maintenant()))


def _remplacer_signature(bon: BonSortie, sig: SignatureSaisie) -> None:
    for s in list(bon.signatures):
        if s.role_signataire == sig.role:
            bon.signatures.remove(s)
    bon.signatures.append(Signature(role_signataire=sig.role, nom=sig.nom.strip(), image_png=sig.image_png,
                                    utilisateur_id=sig.utilisateur_id, date_heure=maintenant()))


def _signature_valide(sig: SignatureSaisie | None) -> bool:
    return bool(sig and sig.nom.strip() and sig.image_png.startswith("data:image/png;base64,")
                and len(sig.image_png) > 200)


def signer_demandeur(db: Session, bon: BonSortie, user: Utilisateur, sig: SignatureSaisie) -> None:
    if not peut_signer_demandeur(bon, user):
        raise BlocageError(["Vous ne pouvez pas signer ce bon."])
    if not _signature_valide(sig):
        raise BlocageError(["Signature vide : veuillez signer dans le cadre et indiquer le nom."])
    sig.role = "DEMANDEUR"
    _remplacer_signature(bon, sig)
    journaliser(db, bon, user, "Signature du demandeur")


def executer_action(db: Session, bon: BonSortie, action: str, user: Utilisateur,
                    commentaire: str = "", signatures: list[SignatureSaisie] | None = None,
                    jour: date | None = None) -> None:
    """Fait passer le bon à l'étape suivante, ou lève BlocageError avec les motifs.

    Ne fait pas de commit : c'est à l'appelant de valider (commit) ou d'annuler
    (rollback) la transaction.
    """
    if action not in ACTIONS:
        raise BlocageError([f"Action inconnue : {action}."])
    libelle, roles, depart, arrivee = ACTIONS[action]
    if user.role not in roles:
        raise BlocageError([f"Votre rôle ({user.role_libelle}) ne permet pas l'action « {libelle} »."])

    motifs: list[str] = []
    # Le poste de garde a ses propres messages, plus explicites
    if action == "confirmer_sortie":
        motifs += controles_confirmation_garde(bon, jour)
    elif bon.statut not in depart:
        motifs.append(f"Action « {libelle} » impossible au statut « {STATUTS.get(bon.statut)} ».")

    if action == "valider_hse" and bon.statut == BROUILLON:
        motifs += controles_validation_hse(bon, jour)
    if action in ("refuser", "annuler") and not (commentaire or "").strip():
        motifs.append("Un motif est obligatoire.")

    sigs = {s.role: s for s in (signatures or [])}
    for role in SIGNATURES_ACTION.get(action, []):
        if not _signature_valide(sigs.get(role)):
            motifs.append(f"Signature manquante : {ROLES_SIGNATURE[role]} (nom + signature).")

    if motifs:
        raise BlocageError(motifs)

    for role in SIGNATURES_ACTION.get(action, []):
        _remplacer_signature(bon, sigs[role])

    ancien = bon.statut
    if action == "refuser":
        # Le contenu va être corrigé : les validations précédentes ne valent plus
        for s in list(bon.signatures):
            if s.role_signataire != "DEMANDEUR":
                bon.signatures.remove(s)
    if action == "confirmer_sortie":
        horodatage = maintenant()
        bon.heure_sortie = horodatage.time()
        if sigs["CHAUFFEUR"].nom.strip():
            bon.nom_chauffeur = bon.nom_chauffeur or sigs["CHAUFFEUR"].nom.strip()

    bon.statut = arrivee
    bon.statut_depuis = maintenant()
    journaliser(db, bon, user, libelle, ancien, arrivee, commentaire)
