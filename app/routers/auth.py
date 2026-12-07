from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import RedirectResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Utilisateur
from app.services.securite import verifier_mot_de_passe
from app.web import flash, rendre, utilisateur_courant

router = APIRouter()


@router.get("/login")
def page_login(request: Request, suivant: str = "/"):
    return rendre(request, "login.html", None, suivant=suivant)


@router.post("/login")
def connexion(request: Request, identifiant: str = Form(...), mot_de_passe: str = Form(...),
              suivant: str = Form("/"), db: Session = Depends(get_db)):
    user = db.scalar(select(Utilisateur).where(Utilisateur.identifiant == identifiant.strip().lower()))
    if not user or not user.actif or not verifier_mot_de_passe(mot_de_passe, user.mot_de_passe_hash):
        flash(request, "Identifiant ou mot de passe incorrect.", "erreur")
        return RedirectResponse(f"/login?suivant={suivant}", status_code=303)
    request.session.clear()
    request.session["uid"] = user.id
    if not suivant.startswith("/") or suivant.startswith("//"):
        suivant = "/"
    return RedirectResponse(suivant, status_code=303)


@router.get("/logout")
def deconnexion(request: Request):
    request.session.clear()
    return RedirectResponse("/login", status_code=303)


@router.get("/")
def accueil(user: Utilisateur = Depends(utilisateur_courant)):
    cible = {"GARDE": "/garde", "DEMANDEUR": "/bons"}.get(user.role, "/tableau-de-bord")
    return RedirectResponse(cible, status_code=303)
