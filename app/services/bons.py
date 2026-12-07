"""Enregistrement des bons depuis le formulaire, et filtres de recherche."""
from dataclasses import dataclass
from datetime import date

from sqlalchemy import Select, or_, select
from sqlalchemy.orm import Session, selectinload

from app.models import BonSortie, LigneBon, Prestataire, TypeDechet, Utilisateur
from app.services.numerotation import attribuer_numero
from app.services.workflow import journaliser


def _float(v) -> float | None:
    if v is None or str(v).strip() == "":
        return None
    try:
        return round(float(str(v).replace(",", ".").replace(" ", "")), 2)
    except ValueError:
        return None


def _int(v) -> int | None:
    f = _float(v)
    return int(f) if f is not None else None


def _date(v) -> date | None:
    try:
        return date.fromisoformat(str(v)) if v else None
    except ValueError:
        return None


def appliquer_formulaire(db: Session, bon: BonSortie, form: dict) -> None:
    """Copie les champs du formulaire dans le bon (en-tête + lignes cochées)."""
    bon.date_sortie = _date(form.get("date_sortie")) or bon.date_sortie or date.today()
    bon.service_id = _int(form.get("service_id"))
    bon.demandeur_nom = (form.get("demandeur_nom") or "").strip()
    bon.demandeur_matricule = (form.get("demandeur_matricule") or "").strip()
    bon.prestataire_id = _int(form.get("prestataire_id"))
    bon.transporteur = (form.get("transporteur") or "").strip()
    bon.immatriculation = (form.get("immatriculation") or "").strip().upper()
    bon.nom_chauffeur = (form.get("nom_chauffeur") or "").strip()
    bon.destination_finale = form.get("destination_finale") or ""
    bon.num_bordereau_suivi = (form.get("num_bordereau_suivi") or "").strip()
    bon.observations = (form.get("observations") or "").strip()

    # N° d'autorisation recopié depuis la fiche prestataire (gardé tel quel ensuite)
    prest = db.get(Prestataire, bon.prestataire_id) if bon.prestataire_id else None
    bon.prestataire = prest
    bon.num_autorisation_collecteur = prest.num_autorisation if prest else ""
    if prest and not bon.transporteur:
        bon.transporteur = prest.nom

    # Lignes : une par type de déchet coché
    types = {t.id: t for t in db.scalars(select(TypeDechet))}
    existantes = {l.type_dechet_id: l for l in bon.lignes}
    gardees = []
    for tid, t in types.items():
        if not form.get(f"ligne_{tid}_coche"):
            continue
        ligne = existantes.get(tid) or LigneBon(type_dechet_id=tid, type_dechet=t)
        ligne.conditionnement = (form.get(f"ligne_{tid}_cond") or t.conditionnement_defaut).strip()
        ligne.nb_contenants = _int(form.get(f"ligne_{tid}_nb"))
        ligne.poids_kg = _float(form.get(f"ligne_{tid}_poids"))
        ligne.est_dangereux = t.est_dangereux
        gardees.append(ligne)
    bon.lignes = gardees


def creer_bon(db: Session, user: Utilisateur, form: dict) -> BonSortie:
    bon = BonSortie(statut="BROUILLON", demandeur_id=user.id)
    appliquer_formulaire(db, bon, form)
    if user.role == "DEMANDEUR":
        bon.demandeur_nom = bon.demandeur_nom or user.nom
        bon.demandeur_matricule = bon.demandeur_matricule or user.matricule
    attribuer_numero(db, bon, bon.date_sortie.year)
    db.add(bon)
    journaliser(db, bon, user, "Création du bon", "", "BROUILLON")
    return bon


@dataclass
class Filtres:
    q: str = ""
    du: date | None = None
    au: date | None = None
    statut: str = ""
    type_dechet_id: int | None = None
    prestataire_id: int | None = None
    service_id: int | None = None

    @classmethod
    def depuis(cls, params) -> "Filtres":
        return cls(q=(params.get("q") or "").strip(), du=_date(params.get("du")), au=_date(params.get("au")),
                   statut=params.get("statut") or "", type_dechet_id=_int(params.get("type_dechet_id")),
                   prestataire_id=_int(params.get("prestataire_id")), service_id=_int(params.get("service_id")))

    def query_string(self) -> str:
        from urllib.parse import urlencode
        d = {k: v for k, v in self.__dict__.items() if v not in (None, "")}
        return urlencode({k: (v.isoformat() if isinstance(v, date) else v) for k, v in d.items()})


def requete_bons(f: Filtres, user: Utilisateur | None = None) -> Select:
    stmt = (select(BonSortie)
            .options(selectinload(BonSortie.lignes).selectinload(LigneBon.type_dechet),
                     selectinload(BonSortie.prestataire), selectinload(BonSortie.service),
                     selectinload(BonSortie.signatures))
            .order_by(BonSortie.date_sortie.desc(), BonSortie.id.desc()))
    if user is not None and user.role == "DEMANDEUR":
        stmt = stmt.where(BonSortie.demandeur_id == user.id)
    if f.q:
        motif = f"%{f.q}%"
        stmt = stmt.where(or_(BonSortie.numero.ilike(motif), BonSortie.immatriculation.ilike(motif),
                              BonSortie.demandeur_nom.ilike(motif), BonSortie.nom_chauffeur.ilike(motif),
                              BonSortie.num_bordereau_suivi.ilike(motif)))
    if f.du:
        stmt = stmt.where(BonSortie.date_sortie >= f.du)
    if f.au:
        stmt = stmt.where(BonSortie.date_sortie <= f.au)
    if f.statut:
        stmt = stmt.where(BonSortie.statut == f.statut)
    if f.prestataire_id:
        stmt = stmt.where(BonSortie.prestataire_id == f.prestataire_id)
    if f.service_id:
        stmt = stmt.where(BonSortie.service_id == f.service_id)
    if f.type_dechet_id:
        stmt = stmt.where(BonSortie.lignes.any(LigneBon.type_dechet_id == f.type_dechet_id))
    return stmt
