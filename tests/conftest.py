"""Base de données de test en mémoire, recréée pour chaque test."""
import base64
from datetime import date, timedelta
from io import BytesIO

import pytest
from PIL import Image, ImageDraw
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.database import Base, make_engine
from app.models import VehiculeAutorise, Prestataire, Service, TypeDechet, Utilisateur
from app.services.securite import hacher_mot_de_passe
from app.services.workflow import SignatureSaisie


def _png() -> str:
    img = Image.new("RGB", (300, 100), "white")
    ImageDraw.Draw(img).line([(10, 80), (100, 20), (200, 70), (290, 30)], fill="black", width=4)
    buf = BytesIO()
    img.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


SIG_PNG = _png()


def sig(role: str, nom: str = "Testeur") -> SignatureSaisie:
    return SignatureSaisie(role, nom, SIG_PNG)


@pytest.fixture
def engine():
    eng = make_engine("sqlite://", poolclass=StaticPool)
    from app import models  # noqa: F401
    Base.metadata.create_all(eng)
    return eng


@pytest.fixture
def db(engine):
    Session = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)
    s = Session()
    yield s
    s.close()


@pytest.fixture
def ref(db):
    """Référentiels minimaux : services, 2 déchets, 3 prestataires, 1 utilisateur par rôle."""
    auj = date.today()
    prod = Service(nom="Production")
    carton = TypeDechet(libelle="Carton", categorie="NON_DANGEREUX", conditionnement_defaut="Balles")
    huile = TypeDechet(libelle="Huile usagée", categorie="DANGEREUX", conditionnement_defaut="Fût")
    p_ok = Prestataire(nom="Agréé DD", num_autorisation="A-1", autorise_dangereux=True,
                       date_expiration_autorisation=auj + timedelta(days=200))
    p_nd = Prestataire(nom="Non agréé DD", num_autorisation="A-2", autorise_dangereux=False,
                       date_expiration_autorisation=auj + timedelta(days=200))
    p_exp = Prestataire(nom="Expiré", num_autorisation="A-3", autorise_dangereux=True,
                        date_expiration_autorisation=auj - timedelta(days=1))
    users = {r: Utilisateur(nom=f"User {r}", matricule=r[:3], identifiant=r.lower(), role=r, service=prod,
                            mot_de_passe_hash=hacher_mot_de_passe("pw"))
             for r in ("DEMANDEUR", "HSE", "MAGASIN", "GARDE", "LECTURE")}
    for p in (p_ok, p_nd, p_exp):  # véhicule des bons de test (12345-A-40), sur l'autorisation
        p.vehicules = [VehiculeAutorise(immatriculation="12345-أ-40", description="Camion test")]
    db.add_all([prod, carton, huile, p_ok, p_nd, p_exp, *users.values()])
    db.commit()
    return {"service": prod, "carton": carton, "huile": huile, "p_ok": p_ok, "p_nd": p_nd, "p_exp": p_exp, **users}
