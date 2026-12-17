"""Gestion des référentiels (HSE uniquement) : déchets, prestataires, services, utilisateurs.

Rien n'est supprimé : on désactive (case « actif ») pour garder l'historique des bons.
"""
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import RedirectResponse
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import CATEGORIES, ROLES, TYPES_DOCS_PRESTATAIRE, DocumentPrestataire, Prestataire, Service, TypeDechet, Utilisateur, VehiculeAutorise
from app.services import pieces as pj
from app.services import vehicules
from app.services.securite import hacher_mot_de_passe
from app.web import exige_roles, flash, rendre, utilisateur_courant

router = APIRouter(prefix="")
HSE = exige_roles("HSE")


def _txt(form, cle):
    return (form.get(cle) or "").strip()


def _enregistrer(request, db, objet, url, libelle):
    try:
        db.add(objet)
        db.commit()
        flash(request, f"{libelle} enregistré.", "succes")
    except IntegrityError:
        db.rollback()
        flash(request, f"{libelle} : ce nom ou identifiant existe déjà.", "erreur")
    return RedirectResponse(url, status_code=303)


# --- Types de déchets -----------------------------------------------------------

@router.get("/referentiels/dechets")
def dechets(request: Request, id: int | None = None, db: Session = Depends(get_db), user=Depends(HSE)):
    items = db.scalars(select(TypeDechet).order_by(TypeDechet.ordre, TypeDechet.id)).all()
    edition = db.get(TypeDechet, id) if id else None
    return rendre(request, "referentiels/dechets.html", user, items=items, edition=edition)


@router.post("/referentiels/dechets")
async def enregistrer_dechet(request: Request, db: Session = Depends(get_db), user=Depends(HSE)):
    form = await request.form()
    t = db.get(TypeDechet, int(form["id"])) if form.get("id") else TypeDechet()
    t.libelle = _txt(form, "libelle")
    t.categorie = form.get("categorie") if form.get("categorie") in CATEGORIES else "NON_DANGEREUX"
    t.conditionnement_defaut = _txt(form, "conditionnement_defaut")
    t.destination_defaut = _txt(form, "destination_defaut")
    t.code_dechet = _txt(form, "code_dechet")
    t.ordre = int(form.get("ordre") or 0)
    t.actif = bool(form.get("actif"))
    if not t.libelle:
        flash(request, "Le libellé est obligatoire.", "erreur")
        return RedirectResponse("/referentiels/dechets", status_code=303)
    return _enregistrer(request, db, t, "/referentiels/dechets", "Type de déchet")


# --- Prestataires -------------------------------------------------------------------

@router.get("/referentiels/prestataires")
def prestataires(request: Request, id: int | None = None, db: Session = Depends(get_db), user=Depends(HSE)):
    items = db.scalars(select(Prestataire).order_by(Prestataire.nom)).all()
    types = db.scalars(select(TypeDechet).order_by(TypeDechet.ordre, TypeDechet.id)).all()
    edition = db.get(Prestataire, id) if id else None
    return rendre(request, "referentiels/prestataires.html", user, items=items, types=types, edition=edition,
                  aujourdhui=date.today(), TYPES_DOCS_PRESTATAIRE=TYPES_DOCS_PRESTATAIRE,
                  extensions_pieces=",".join(pj.config.EXTENSIONS_PIECES), taille_max_piece=pj.config.TAILLE_MAX_PIECE_MO)


@router.post("/referentiels/prestataires")
async def enregistrer_prestataire(request: Request, db: Session = Depends(get_db), user=Depends(HSE)):
    form = await request.form()
    p = db.get(Prestataire, int(form["id"])) if form.get("id") else Prestataire()
    p.nom = _txt(form, "nom")
    p.contact = _txt(form, "contact")
    p.telephone = _txt(form, "telephone")
    p.email = _txt(form, "email")
    p.num_autorisation = _txt(form, "num_autorisation")
    try:
        p.date_expiration_autorisation = date.fromisoformat(form.get("date_expiration_autorisation") or "")
    except ValueError:
        p.date_expiration_autorisation = None
    p.autorise_dangereux = bool(form.get("autorise_dangereux"))
    p.actif = bool(form.get("actif"))
    ids = {int(v) for v in form.getlist("types_acceptes")}
    p.types_acceptes = [t for t in db.scalars(select(TypeDechet)) if t.id in ids]
    if not p.nom:
        flash(request, "Le nom est obligatoire.", "erreur")
        return RedirectResponse("/referentiels/prestataires", status_code=303)
    # Véhicules autorisés : une ligne par véhicule « immatriculation ; description »
    existants = {vehicules.normaliser(v.immatriculation): v for v in p.vehicules}
    gardes = []
    for immat, desc in vehicules.lire_liste(form.get("vehicules", "")):
        v = existants.get(vehicules.normaliser(immat)) or VehiculeAutorise()
        v.immatriculation, v.description = immat, desc
        gardes.append(v)
    p.vehicules = gardes
    return _enregistrer(request, db, p, "/referentiels/prestataires", "Prestataire")


# --- Documents des prestataires (autorisation scannée…) ------------------------------

@router.post("/referentiels/prestataires/{prestataire_id}/documents")
async def joindre_document(prestataire_id: int, request: Request, db: Session = Depends(get_db), user=Depends(HSE)):
    p = db.get(Prestataire, prestataire_id)
    if p is None:
        raise HTTPException(404, "Prestataire introuvable")
    form = await request.form()
    fichiers = [f for f in form.getlist("fichier") if hasattr(f, "filename") and f.filename]
    retour = f"/referentiels/prestataires?id={p.id}#documents"
    if not fichiers:
        flash(request, "Choisissez un fichier à joindre.", "erreur")
        return RedirectResponse(retour, status_code=303)
    ajoutes = 0
    for f in fichiers:
        try:
            pj.ajouter_document_prestataire(p, user, str(form.get("type_doc", "AUTORISATION")), f.filename, f.file)
            ajoutes += 1
        except pj.PieceRefusee as e:
            flash(request, f"{f.filename} : {e}", "erreur")
    db.commit()
    if ajoutes:
        flash(request, f"{ajoutes} document(s) ajouté(s) pour « {p.nom} ».", "succes")
    return RedirectResponse(retour, status_code=303)


def _charger_document(db: Session, prestataire_id: int, doc_id: int) -> DocumentPrestataire:
    doc = db.get(DocumentPrestataire, doc_id)
    if doc is None or doc.prestataire_id != prestataire_id:
        raise HTTPException(404, "Document introuvable")
    return doc


@router.get("/prestataires/{prestataire_id}/documents/{doc_id}")
def voir_document(prestataire_id: int, doc_id: int, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    """Consultable par tous les utilisateurs connectés (ex. le garde vérifie l'autorisation)."""
    return pj.reponse_fichier(_charger_document(db, prestataire_id, doc_id))


@router.post("/referentiels/prestataires/{prestataire_id}/documents/{doc_id}/supprimer")
def supprimer_document(prestataire_id: int, doc_id: int, request: Request, db: Session = Depends(get_db),
                       user=Depends(HSE)):
    doc = _charger_document(db, prestataire_id, doc_id)
    pj.supprimer_document_prestataire(db, doc)
    db.commit()
    flash(request, "Document supprimé.", "succes")
    return RedirectResponse(f"/referentiels/prestataires?id={prestataire_id}#documents", status_code=303)


# --- Services ---------------------------------------------------------------------------

@router.get("/referentiels/services")
def services(request: Request, id: int | None = None, db: Session = Depends(get_db), user=Depends(HSE)):
    items = db.scalars(select(Service).order_by(Service.id)).all()
    return rendre(request, "referentiels/services.html", user, items=items,
                  edition=db.get(Service, id) if id else None)


@router.post("/referentiels/services")
async def enregistrer_service(request: Request, db: Session = Depends(get_db), user=Depends(HSE)):
    form = await request.form()
    s = db.get(Service, int(form["id"])) if form.get("id") else Service()
    s.nom = _txt(form, "nom")
    s.actif = bool(form.get("actif"))
    if not s.nom:
        flash(request, "Le nom est obligatoire.", "erreur")
        return RedirectResponse("/referentiels/services", status_code=303)
    return _enregistrer(request, db, s, "/referentiels/services", "Service")


# --- Utilisateurs -------------------------------------------------------------------------

@router.get("/utilisateurs")
def utilisateurs(request: Request, id: int | None = None, db: Session = Depends(get_db), user=Depends(HSE)):
    items = db.scalars(select(Utilisateur).order_by(Utilisateur.role, Utilisateur.nom)).all()
    services = db.scalars(select(Service).order_by(Service.id)).all()
    return rendre(request, "referentiels/utilisateurs.html", user, items=items, services=services,
                  edition=db.get(Utilisateur, id) if id else None)


@router.post("/utilisateurs")
async def enregistrer_utilisateur(request: Request, db: Session = Depends(get_db), user=Depends(HSE)):
    form = await request.form()
    nouveau = not form.get("id")
    u = Utilisateur() if nouveau else db.get(Utilisateur, int(form["id"]))
    u.nom = _txt(form, "nom")
    u.matricule = _txt(form, "matricule")
    u.identifiant = _txt(form, "identifiant").lower()
    u.role = form.get("role") if form.get("role") in ROLES else "LECTURE"
    u.service_id = int(form["service_id"]) if form.get("service_id") else None
    u.actif = bool(form.get("actif"))
    mdp = form.get("mot_de_passe") or ""
    if mdp:
        u.mot_de_passe_hash = hacher_mot_de_passe(mdp)
    if not u.nom or not u.identifiant or (nouveau and not mdp):
        db.rollback()
        flash(request, "Nom, identifiant et mot de passe (pour un nouvel utilisateur) sont obligatoires.", "erreur")
        return RedirectResponse("/utilisateurs", status_code=303)
    if u.id == user.id and (u.role != "HSE" or not u.actif):
        db.rollback()
        flash(request, "Vous ne pouvez pas retirer votre propre rôle HSE ni vous désactiver.", "erreur")
        return RedirectResponse("/utilisateurs", status_code=303)
    return _enregistrer(request, db, u, "/utilisateurs", "Utilisateur")
