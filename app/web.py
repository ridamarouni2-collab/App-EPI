"""Outils communs aux pages : gabarits, utilisateur connecté, messages flash."""
from datetime import date, datetime

from fastapi import Depends, Request
from fastapi.templating import Jinja2Templates
from sqlalchemy.orm import Session

from app.config import BASE_DIR, NOM_SITE, PIED_DE_PAGE
from app.database import get_db
from app.models import CATEGORIES, DESTINATIONS, ROLES, ROLES_SIGNATURE, Utilisateur
from app.services.workflow import ACTIONS, STATUTS

templates = Jinja2Templates(directory=str(BASE_DIR / "app" / "templates"))


def _fmt_date(v):
    if not v:
        return ""
    if isinstance(v, datetime):
        return v.strftime("%d/%m/%Y %H:%M")
    if isinstance(v, date):
        return v.strftime("%d/%m/%Y")
    return str(v)


def _fmt_kg(v):
    if v is None:
        return ""
    texte = f"{v:,.3f}".rstrip("0")  # jusqu'à 3 décimales (précision au gramme), au moins 1
    if texte.endswith("."):
        texte += "0"
    return texte.replace(",", " ").replace(".", ",")


templates.env.filters["date_fr"] = _fmt_date
templates.env.filters["kg"] = _fmt_kg
templates.env.filters["saisie_kg"] = lambda v: (f"{v:.3f}".rstrip("0").rstrip(".") or "0").replace(".", ",")
from app.services import vehicules as _vehicules  # noqa: E402
templates.env.globals["verif_vehicule"] = _vehicules.verifier
templates.env.filters["plaque"] = _vehicules.affichage
templates.env.filters["vehicules_json"] = lambda p: __import__("json").dumps(
    [[_vehicules.normaliser(v.immatriculation), v.immatriculation, v.description] for v in p.vehicules], ensure_ascii=False)
templates.env.filters["pct"] = lambda v: f"{v:.1f}".replace(".", ",")
templates.env.globals.update(STATUTS=STATUTS, DESTINATIONS=DESTINATIONS, CATEGORIES=CATEGORIES, ROLES=ROLES,
                             ROLES_SIGNATURE=ROLES_SIGNATURE, ACTIONS=ACTIONS, NOM_SITE=NOM_SITE,
                             PIED_DE_PAGE=PIED_DE_PAGE)


class NonConnecte(Exception):
    pass


class AccesRefuse(Exception):
    pass


def utilisateur_courant(request: Request, db: Session = Depends(get_db)) -> Utilisateur:
    uid = request.session.get("uid")
    user = db.get(Utilisateur, uid) if uid else None
    if user is None or not user.actif:
        raise NonConnecte()
    return user


def exige_roles(*roles: str):
    def dependance(user: Utilisateur = Depends(utilisateur_courant)) -> Utilisateur:
        if user.role not in roles:
            raise AccesRefuse()
        return user
    return dependance


def flash(request: Request, message: str, categorie: str = "info") -> None:
    # réaffecter la liste (et non la modifier sur place) pour que la session soit bien réenregistrée
    request.session["flash"] = [*request.session.get("flash", []), {"m": message, "c": categorie}]


def rendre(request: Request, gabarit: str, user: Utilisateur | None = None, **ctx):
    messages = request.session.pop("flash", [])
    return templates.TemplateResponse(request, gabarit, {"user": user, "messages": messages, **ctx})
