"""Crée la base de données et la remplit avec des données de démonstration.

Utilisation (depuis le dossier du projet) :
    python -m scripts.init_demo            # crée la base si elle est vide
    python -m scripts.init_demo --reset    # EFFACE tout et recrée les données de démo
    python -m scripts.init_demo --vide     # crée seulement les référentiels + le compte HSE (pas de bons)
"""
import base64
import random
import sys
from datetime import date, datetime, time, timedelta
from io import BytesIO
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from PIL import Image, ImageDraw  # noqa: E402  (installé avec reportlab)
from sqlalchemy import select  # noqa: E402

from app.database import Base, SessionLocal, engine, init_db  # noqa: E402
from app.models import (BonSortie, Historique, LigneBon, Prestataire, Service, Signature,  # noqa: E402
                        TypeDechet, Utilisateur)
from app.services.numerotation import formater_numero  # noqa: E402
from app.services.securite import hacher_mot_de_passe  # noqa: E402

TYPES = [
    # libellé, catégorie, conditionnement, destination par défaut, (kg min, kg max)
    ("Carton", "NON_DANGEREUX", "Balles / big-bag", "Recyclage", (150, 900)),
    ("Aluminium (chutes, copeaux)", "NON_DANGEREUX", "Bac métallique", "Recyclage", (80, 600)),
    ("Tubes (rebuts)", "NON_DANGEREUX", "Bac / caisse", "Recyclage", (50, 400)),
    ("Hoses / flexibles (rebuts)", "NON_DANGEREUX", "Big-bag / caisse", "Valorisation", (60, 350)),
    ("Caoutchouc", "NON_DANGEREUX", "Big-bag", "Valorisation", (40, 300)),
    ("Palettes bois", "NON_DANGEREUX", "Pile / unité", "Réemploi / recyclage", (200, 1200)),
    ("Bidons souillés", "DANGEREUX", "Bidons fermés sur palette", "Élimination agréée", (30, 180)),
    ("Chiffons souillés", "DANGEREUX", "Fût fermé étiqueté", "Élimination agréée", (20, 120)),
    ("Huile usagée", "DANGEREUX", "Fût / cuve sur rétention", "Régénération / élimination agréée", (100, 800)),
]
SERVICES = ["Production", "Magasin", "Maintenance", "Qualité", "Autre"]


def scribble(nom: str) -> str:
    """Fabrique une fausse signature manuscrite (PNG en base64)."""
    rnd = random.Random(nom)
    img = Image.new("RGB", (600, 200), "white")
    d = ImageDraw.Draw(img)
    x, y = 60, 120
    pts = [(x, y)]
    for _ in range(14):
        x += rnd.randint(20, 40)
        y = max(40, min(170, y + rnd.randint(-55, 55)))
        pts.append((x, y))
    d.line(pts, fill=(11, 42, 91), width=5, joint="curve")
    d.line([(70, 160), (x - 20, 150)], fill=(11, 42, 91), width=3)
    buf = BytesIO()
    img.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def creer_referentiels(db) -> dict:
    services = {n: Service(nom=n) for n in SERVICES}
    db.add_all(services.values())
    types = {}
    for i, (lib, cat, cond, dest, _) in enumerate(TYPES):
        types[lib] = TypeDechet(libelle=lib, categorie=cat, conditionnement_defaut=cond, destination_defaut=dest,
                                ordre=i + 1)
    db.add_all(types.values())
    db.add(Utilisateur(nom="Administrateur HSE", matricule="HSE001", identifiant="hse",
                       mot_de_passe_hash=hacher_mot_de_passe("hse123"), role="HSE", service=services["Autre"]))
    db.flush()
    return {"services": services, "types": types}


def creer_demo(db, ref: dict) -> None:
    rnd = random.Random(2026)
    auj = date.today()
    S, T = ref["services"], ref["types"]

    users = {
        "demandeur": Utilisateur(nom="Youssef Amrani", matricule="P1024", identifiant="demandeur", role="DEMANDEUR",
                                 service=S["Production"], mot_de_passe_hash=hacher_mot_de_passe("demo123")),
        "maintenance": Utilisateur(nom="Hamza Tazi", matricule="M2051", identifiant="maintenance", role="DEMANDEUR",
                                   service=S["Maintenance"], mot_de_passe_hash=hacher_mot_de_passe("demo123")),
        "magasin": Utilisateur(nom="Nadia Bennani", matricule="L3310", identifiant="magasin", role="MAGASIN",
                               service=S["Magasin"], mot_de_passe_hash=hacher_mot_de_passe("demo123")),
        "garde": Utilisateur(nom="Mohamed Alaoui", matricule="S4102", identifiant="garde", role="GARDE",
                             mot_de_passe_hash=hacher_mot_de_passe("demo123")),
        "lecture": Utilisateur(nom="Direction usine", matricule="", identifiant="lecture", role="LECTURE",
                               mot_de_passe_hash=hacher_mot_de_passe("demo123")),
    }
    db.add_all(users.values())
    hse = db.scalar(select(Utilisateur).where(Utilisateur.identifiant == "hse"))

    t = lambda *noms: [T[n] for n in noms]  # noqa: E731
    P = {
        "eco": Prestataire(nom="EcoRecycle Tanger", contact="M. Karim Fassi", telephone="0539 00 00 01",
                           num_autorisation="AUT-ND-2025-114", date_expiration_autorisation=date(auj.year + 1, 6, 30),
                           autorise_dangereux=False,
                           types_acceptes=t("Carton", "Aluminium (chutes, copeaux)", "Tubes (rebuts)", "Palettes bois")),
        "valoris": Prestataire(nom="Valoris Nord", contact="Mme Salma Chraibi", telephone="0539 00 00 02",
                               num_autorisation="AUT-ND-2024-087", date_expiration_autorisation=auj + timedelta(days=20),
                               autorise_dangereux=False,
                               types_acceptes=t("Hoses / flexibles (rebuts)", "Caoutchouc", "Palettes bois")),
        "magreb": Prestataire(nom="MagrebEnviro Services", contact="M. Omar Benjelloun", telephone="0539 00 00 03",
                              num_autorisation="AUT-DD-2025-031", date_expiration_autorisation=date(auj.year + 1, 3, 31),
                              autorise_dangereux=True,
                              types_acceptes=t("Bidons souillés", "Chiffons souillés", "Huile usagée")),
        "huiles": Prestataire(nom="Huiles Régénérées du Détroit", contact="M. Adil Naciri", telephone="0539 00 00 04",
                              num_autorisation="AUT-DD-2023-012", date_expiration_autorisation=auj - timedelta(days=7),
                              autorise_dangereux=True, types_acceptes=t("Huile usagée")),
    }
    db.add_all(P.values())
    db.flush()

    modeles = [  # prestataire, destination, déchets
        ("eco", "RECYCLAGE", ["Carton", "Aluminium (chutes, copeaux)"]),
        ("eco", "RECYCLAGE", ["Tubes (rebuts)", "Carton"]),
        ("eco", "VENTE_REPRISE", ["Palettes bois"]),
        ("valoris", "VALORISATION", ["Hoses / flexibles (rebuts)", "Caoutchouc"]),
        ("magreb", "ELIMINATION", ["Bidons souillés", "Chiffons souillés"]),
        ("magreb", "VALORISATION", ["Huile usagée"]),
    ]
    chauffeurs = ["Rachid Ouazzani", "Said Lamrani", "Anas Kettani", "Brahim Ziani", "Khalid Berrada"]
    kg = {lib: rng for lib, _, _, _, rng in TYPES}

    def immat():
        return f"{rnd.randint(10000, 99999)}-{rnd.choice('ABDHW')}-{rnd.choice([40, 6, 1, 48])}"

    def nouveau_bon(jour: date, modele, statut: str, demandeur: Utilisateur, avec_poids=True, bordereau=True):
        pk, dest, dechets = modele
        p = P[pk]
        b = BonSortie(date_sortie=jour, statut=statut, service=demandeur.service, demandeur_id=demandeur.id,
                      demandeur_nom=demandeur.nom, demandeur_matricule=demandeur.matricule, prestataire=p,
                      num_autorisation_collecteur=p.num_autorisation, transporteur=p.nom, immatriculation=immat(),
                      nom_chauffeur=rnd.choice(chauffeurs), destination_finale=dest)
        for lib in dechets:
            tdech = T[lib]
            lo, hi = kg[lib]
            b.lignes.append(LigneBon(type_dechet=tdech, conditionnement=tdech.conditionnement_defaut,
                                     nb_contenants=rnd.randint(1, 8),
                                     poids_kg=round(rnd.uniform(lo, hi), 1) if avec_poids else None,
                                     est_dangereux=tdech.est_dangereux))
        if b.contient_dangereux and bordereau:
            b.num_bordereau_suivi = f"BSDD-{jour:%y%m}-{rnd.randint(100, 999)}"
        return b

    def signer(b, role, nom, quand, uid=None):
        b.signatures.append(Signature(role_signataire=role, nom=nom, date_heure=quand, image_png=scribble(nom),
                                      utilisateur_id=uid))

    def hist(b, user, action, ancien, nouveau, quand, commentaire=""):
        b.historique.append(Historique(utilisateur_id=user.id if user else None, utilisateur_nom=user.nom if user else "",
                                       action=action, ancien_statut=ancien, nouveau_statut=nouveau,
                                       commentaire=commentaire, date_heure=quand))

    def derouler(b, jusqua: str, debut: datetime, demandeur):
        """Construit signatures + historique jusqu'au statut voulu."""
        etapes = ["BROUILLON", "VALIDE_HSE", "VALIDE_MAGASIN", "SORTIE_CONFIRMEE", "CLOTURE"]
        quand = debut
        b.cree_le = quand
        hist(b, demandeur, "Création du bon", "", "BROUILLON", quand)
        signer(b, "DEMANDEUR", demandeur.nom, quand + timedelta(minutes=5), demandeur.id)
        hist(b, demandeur, "Signature du demandeur", "", "", quand + timedelta(minutes=5))
        acteurs = {"VALIDE_HSE": (hse, "HSE", "Valider (HSE)"),
                   "VALIDE_MAGASIN": (users["magasin"], "MAGASIN", "Valider (magasin)"),
                   "SORTIE_CONFIRMEE": (users["garde"], "GARDE", "Confirmer la sortie"),
                   "CLOTURE": (hse, None, "Clôturer")}
        precedent = "BROUILLON"
        for e in etapes[1:etapes.index(jusqua) + 1]:
            quand += timedelta(hours=rnd.randint(1, 5))
            u, role, lib = acteurs[e]
            if role:
                signer(b, role, u.nom, quand, u.id)
            if e == "SORTIE_CONFIRMEE":
                signer(b, "CHAUFFEUR", b.nom_chauffeur, quand)
                b.heure_sortie = quand.time().replace(second=0)
            hist(b, u, lib, precedent, e, quand)
            precedent = e
        b.statut_depuis = quand

    bons = []
    # Historique : environ 4 sorties par mois sur les 11 derniers mois, clôturées
    debut = auj.replace(day=1)
    for m in range(11, 0, -1):
        mois = (debut - timedelta(days=30 * m)).replace(day=1)
        for _ in range(rnd.randint(3, 5)):
            jour = mois + timedelta(days=rnd.randint(0, 26))
            modele = rnd.choices(modeles, weights=[5, 3, 3, 3, 2, 2])[0]
            dem = rnd.choice([users["demandeur"], users["maintenance"]])
            b = nouveau_bon(jour, modele, "CLOTURE", dem)
            derouler(b, "CLOTURE", datetime.combine(jour, time(8, rnd.randint(0, 59))), dem)
            bons.append(b)

    # Mois en cours : quelques sorties terminées
    for i in range(min(3, auj.day - 1)):
        jour = auj.replace(day=1) + timedelta(days=i * 2)
        b = nouveau_bon(jour, modeles[i % 3], "CLOTURE", users["demandeur"])
        derouler(b, "CLOTURE", datetime.combine(jour, time(9, 0)), users["demandeur"])
        bons.append(b)

    maint = datetime.now().replace(microsecond=0)
    # Scénarios de démonstration (statuts en cours)
    b = nouveau_bon(auj, modeles[0], "VALIDE_MAGASIN", users["demandeur"])  # prêt à sortir → vert au poste de garde
    b.immatriculation = "12345-A-40"
    derouler(b, "VALIDE_MAGASIN", maint - timedelta(hours=6), users["demandeur"])
    bons.append(b)

    b = nouveau_bon(auj - timedelta(days=9), ("huiles", "VALORISATION", ["Huile usagée"]), "VALIDE_MAGASIN",
                    users["maintenance"])  # validé avant l'expiration de l'autorisation → bloqué au poste de garde
    b.immatriculation = "67890-B-40"
    b.observations = "Fûts de 200 L, étiquetés, sur palette avec bac de rétention."
    derouler(b, "VALIDE_MAGASIN", (maint - timedelta(days=9)).replace(hour=8), users["maintenance"])
    bons.append(b)

    b = nouveau_bon(auj - timedelta(days=3), modeles[4], "BROUILLON", users["maintenance"],
                    avec_poids=False, bordereau=False)  # brouillon bloqué depuis 3 jours
    derouler(b, "BROUILLON", (maint - timedelta(days=3)).replace(hour=9), users["maintenance"])
    bons.append(b)

    b = nouveau_bon(auj, modeles[3], "VALIDE_HSE", users["demandeur"])  # attend le magasin
    derouler(b, "VALIDE_HSE", maint - timedelta(hours=20), users["demandeur"])
    bons.append(b)

    b = nouveau_bon(auj, modeles[5], "BROUILLON", users["maintenance"])  # complet, prêt pour la validation HSE
    derouler(b, "BROUILLON", maint - timedelta(hours=2), users["maintenance"])
    bons.append(b)

    b = nouveau_bon(auj, ("eco", "RECYCLAGE", ["Carton"]), "BROUILLON", users["demandeur"], avec_poids=False)
    hist(b, users["demandeur"], "Création du bon", "", "BROUILLON", maint - timedelta(minutes=30))
    b.statut_depuis = maint - timedelta(minutes=30)
    bons.append(b)  # brouillon non signé, poids à saisir

    b = nouveau_bon(auj - timedelta(days=1), modeles[2], "SORTIE_CONFIRMEE", users["demandeur"])  # à clôturer
    derouler(b, "SORTIE_CONFIRMEE", (maint - timedelta(days=1)).replace(hour=8), users["demandeur"])
    bons.append(b)

    # Numérotation chronologique, remise à zéro chaque année
    bons.sort(key=lambda x: (x.date_sortie, x.cree_le or maint))
    compteur: dict[int, int] = {}
    for b in bons:
        compteur[b.date_sortie.year] = compteur.get(b.date_sortie.year, 0) + 1
        b.annee, b.sequence = b.date_sortie.year, compteur[b.date_sortie.year]
        b.numero = formater_numero(b.sequence, b.annee)
    db.add_all(bons)


def main():
    reset = "--reset" in sys.argv
    vide = "--vide" in sys.argv
    if reset:
        Base.metadata.drop_all(engine)
    init_db()
    with SessionLocal() as db:
        if db.scalar(select(Utilisateur).limit(1)):
            print("La base contient déjà des données. Utilisez --reset pour tout effacer et recommencer.")
            return
        ref = creer_referentiels(db)
        if not vide:
            creer_demo(db, ref)
        db.commit()
    print("Base de données prête.")
    print("Comptes :  hse / hse123  (administrateur HSE)")
    if not vide:
        print("           demandeur, maintenance, magasin, garde, lecture  (mot de passe : demo123)")


if __name__ == "__main__":
    main()
