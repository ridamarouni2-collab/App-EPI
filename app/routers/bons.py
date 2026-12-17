"""Pages des bons de sortie : liste, création, modification, détail, actions, PDF."""
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import FileResponse, RedirectResponse, Response
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import TYPES_PIECES, BonSortie, PieceJointe, Prestataire, Service, TypeDechet, Utilisateur
from app.services import pieces as pj
from app.services import workflow as wf
from app.services.bons import Filtres, appliquer_formulaire, corriger_bon, creer_bon, requete_bons
from app.services.excel import export_bons
from app.services.pdf_bon import generer_pdf_bon, generer_pdf_vierge
from app.web import AccesRefuse, exige_roles, flash, rendre, utilisateur_courant

router = APIRouter()

ROLES_LISTE = ("DEMANDEUR", "HSE", "MAGASIN", "LECTURE")


def _referentiels(db: Session, bon: BonSortie | None = None) -> dict:
    """Listes pour les menus déroulants (actifs + valeur déjà choisie sur le bon)."""
    services = db.scalars(select(Service).order_by(Service.id)).all()
    prestataires = db.scalars(select(Prestataire).order_by(Prestataire.nom)).all()
    types = db.scalars(select(TypeDechet).order_by(TypeDechet.ordre, TypeDechet.id)).all()
    garder = lambda o, champ: o.actif or (bon is not None and getattr(bon, champ) == o.id)  # noqa: E731
    lignes = {l.type_dechet_id for l in bon.lignes} if bon else set()
    return {
        "services": [s for s in services if garder(s, "service_id")],
        "prestataires": [p for p in prestataires if garder(p, "prestataire_id")],
        "types": [t for t in types if t.actif or t.id in lignes],
        "tous_types": types, "tous_prestataires": prestataires, "tous_services": services,
    }


def _charger(db: Session, bon_id: int, user: Utilisateur) -> BonSortie:
    bon = db.get(BonSortie, bon_id)
    if bon is None:
        raise HTTPException(404, "Bon introuvable")
    if not wf.peut_voir(bon, user):
        raise AccesRefuse()
    return bon


@router.get("/bons")
def liste_bons(request: Request, db: Session = Depends(get_db), user=Depends(exige_roles(*ROLES_LISTE))):
    f = Filtres.depuis(request.query_params)
    bons = db.scalars(requete_bons(f, user)).all()
    return rendre(request, "bons/liste.html", user, bons=bons, f=f, total_kg=sum(b.poids_total for b in bons),
                  **_referentiels(db))


@router.get("/bons/export.xlsx")
def exporter_bons(request: Request, db: Session = Depends(get_db), user=Depends(exige_roles(*ROLES_LISTE))):
    bons = db.scalars(requete_bons(Filtres.depuis(request.query_params), user)).all()
    return Response(export_bons(bons), media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    headers={"Content-Disposition": f'attachment; filename="bons_sortie_{date.today():%Y%m%d}.xlsx"'})


@router.get("/bons/vierge.pdf")
def pdf_vierge(db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    """Bon de sortie vierge à imprimer et remplir à la main (ex. en cas de panne)."""
    types = db.scalars(select(TypeDechet).where(TypeDechet.actif.is_(True))
                       .order_by(TypeDechet.ordre, TypeDechet.id)).all()
    return Response(generer_pdf_vierge(types), media_type="application/pdf",
                    headers={"Content-Disposition": 'inline; filename="Bon-de-sortie-vierge.pdf"'})


@router.get("/bons/nouveau")
def nouveau_bon(request: Request, db: Session = Depends(get_db), user=Depends(exige_roles("DEMANDEUR", "HSE"))):
    vides = {c: "" for c in ("numero", "transporteur", "immatriculation", "nom_chauffeur", "destination_finale",
                             "num_bordereau_suivi", "observations", "num_autorisation_collecteur")}
    bon = BonSortie(date_sortie=date.today(), demandeur_nom=user.nom, demandeur_matricule=user.matricule,
                    service_id=user.service_id, statut="BROUILLON", **vides)
    bon.lignes = []
    return rendre(request, "bons/formulaire.html", user, bon=bon, nouveau=True, **_referentiels(db))


@router.post("/bons/nouveau")
async def creer(request: Request, db: Session = Depends(get_db), user=Depends(exige_roles("DEMANDEUR", "HSE"))):
    form = dict(await request.form())
    for _ in range(3):  # en cas de création simultanée, on reprend le numéro suivant
        try:
            bon = creer_bon(db, user, form)
            db.commit()
            break
        except IntegrityError:
            db.rollback()
    else:
        flash(request, "Impossible d'attribuer un numéro, veuillez réessayer.", "erreur")
        return RedirectResponse("/bons/nouveau", status_code=303)
    flash(request, f"Bon {bon.numero} créé (brouillon).", "succes")
    return RedirectResponse(f"/bons/{bon.id}", status_code=303)


@router.get("/bons/{bon_id}")
def detail_bon(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    return rendre(request, "bons/detail.html", user, bon=bon,
                  motifs=wf.motifs_blocage(bon), avertissements=wf.avertissements(bon),
                  actions=wf.actions_disponibles(bon, user), peut_modifier=wf.peut_modifier(bon, user),
                  peut_corriger=wf.peut_corriger(bon, user),
                  peut_signer=wf.peut_signer_demandeur(bon, user), signatures_action=wf.SIGNATURES_ACTION,
                  types=_referentiels(db, bon)["types"],
                  peut_joindre=pj.peut_joindre(bon, user), TYPES_PIECES=TYPES_PIECES,
                  certificats=pj.certificats(bon), certificat_attendu=pj.certificat_attendu(bon),
                  pieces_supprimables={p.id for p in bon.pieces if pj.peut_supprimer(p, user)},
                  taille_max_piece=pj.config.TAILLE_MAX_PIECE_MO,
                  extensions_pieces=",".join(pj.config.EXTENSIONS_PIECES))


@router.get("/bons/{bon_id}/modifier")
def modifier_bon(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    if not wf.peut_modifier(bon, user):
        flash(request, "Ce bon ne peut plus être modifié.", "erreur")
        return RedirectResponse(f"/bons/{bon.id}", status_code=303)
    return rendre(request, "bons/formulaire.html", user, bon=bon, nouveau=False, **_referentiels(db, bon))


@router.post("/bons/{bon_id}/modifier")
async def enregistrer_bon(bon_id: int, request: Request, db: Session = Depends(get_db),
                          user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    if not wf.peut_modifier(bon, user):
        raise AccesRefuse()
    appliquer_formulaire(db, bon, dict(await request.form()))
    wf.journaliser(db, bon, user, "Modification du brouillon")
    db.commit()
    flash(request, "Bon enregistré.", "succes")
    return RedirectResponse(f"/bons/{bon.id}", status_code=303)


@router.get("/bons/{bon_id}/corriger")
def corriger_page(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    if not wf.peut_corriger(bon, user):
        raise AccesRefuse()
    return rendre(request, "bons/formulaire.html", user, bon=bon, nouveau=False, correction=True,
                  motif_correction="", **_referentiels(db, bon))


@router.post("/bons/{bon_id}/corriger")
async def corriger(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    if not wf.peut_corriger(bon, user):
        raise AccesRefuse()
    form = dict(await request.form())
    try:
        changements = corriger_bon(db, bon, user, form)
    except wf.BlocageError as e:
        # on réaffiche le formulaire avec la saisie, puis on annule tout changement en base
        page = rendre(request, "bons/formulaire.html", user, bon=bon, nouveau=False, correction=True,
                      erreurs=e.motifs, motif_correction=form.get("motif_correction", ""), **_referentiels(db, bon))
        db.rollback()
        return page
    db.commit()
    flash(request, f"Bon corrigé ({len(changements)} modification(s), voir l'historique)." if changements
          else "Aucune modification.", "succes" if changements else "info")
    return RedirectResponse(f"/bons/{bon.id}", status_code=303)


@router.post("/bons/{bon_id}/signer")
async def signer(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    form = await request.form()
    try:
        wf.signer_demandeur(db, bon, user, wf.SignatureSaisie(
            "DEMANDEUR", form.get("sig_DEMANDEUR_nom", ""), form.get("sig_DEMANDEUR_png", ""), user.id))
        db.commit()
        flash(request, "Signature du demandeur enregistrée.", "succes")
    except wf.BlocageError as e:
        db.rollback()
        for m in e.motifs:
            flash(request, m, "erreur")
    return RedirectResponse(f"/bons/{bon.id}", status_code=303)


@router.post("/bons/{bon_id}/action/{action}")
async def action(bon_id: int, action: str, request: Request, db: Session = Depends(get_db),
                 user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user) if user.role != "GARDE" else db.get(BonSortie, bon_id)
    if bon is None:
        raise HTTPException(404, "Bon introuvable")
    form = await request.form()
    retour = form.get("retour") or f"/bons/{bon.id}"
    if not retour.startswith("/") or retour.startswith("//"):
        retour = f"/bons/{bon.id}"
    signatures = []
    for role in wf.SIGNATURES_ACTION.get(action, []):
        signatures.append(wf.SignatureSaisie(
            role, form.get(f"sig_{role}_nom", ""), form.get(f"sig_{role}_png", ""),
            None if role == "CHAUFFEUR" else user.id))
    try:
        wf.executer_action(db, bon, action, user, form.get("commentaire", ""), signatures)
        db.commit()
        flash(request, f"{bon.numero} : {wf.ACTIONS[action][0]} — nouveau statut « {wf.STATUTS[bon.statut]} ».",
              "succes")
    except wf.BlocageError as e:
        db.rollback()
        flash(request, "Action bloquée :", "erreur")
        for m in e.motifs:
            flash(request, m, "erreur")
    return RedirectResponse(retour, status_code=303)


@router.get("/bons/{bon_id}/pdf")
def pdf_bon(bon_id: int, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    types = _referentiels(db, bon)["types"]
    nom = bon.numero.replace("/", "-")
    return Response(generer_pdf_bon(bon, types), media_type="application/pdf",
                    headers={"Content-Disposition": f'inline; filename="{nom}.pdf"'})


# --- Pièces jointes ----------------------------------------------------------------

@router.post("/bons/{bon_id}/pieces")
async def joindre_piece(bon_id: int, request: Request, db: Session = Depends(get_db),
                        user=Depends(utilisateur_courant)):
    bon = _charger(db, bon_id, user)
    if not pj.peut_joindre(bon, user):
        raise AccesRefuse()
    form = await request.form()
    fichiers = [f for f in form.getlist("fichier") if hasattr(f, "filename") and f.filename]
    ancre = "#certificat" if form.get("type_doc") == "CERTIFICAT" else "#pieces"
    if not fichiers:
        flash(request, "Choisissez un fichier à joindre.", "erreur")
        return RedirectResponse(f"/bons/{bon.id}{ancre}", status_code=303)
    ajoutes = 0
    for f in fichiers:
        try:
            pj.ajouter(db, bon, user, str(form.get("type_doc", "AUTRE")), f.filename, f.file)
            ajoutes += 1
        except pj.PieceRefusee as e:
            flash(request, f"{f.filename} : {e}", "erreur")
    db.commit()
    if ajoutes:
        flash(request, "Certificat d'élimination ajouté." if ancre == "#certificat"
              else f"{ajoutes} pièce(s) jointe(s) ajoutée(s).", "succes")
    return RedirectResponse(f"/bons/{bon.id}{ancre}", status_code=303)


def _charger_piece(db: Session, bon_id: int, piece_id: int, user: Utilisateur) -> PieceJointe:
    bon = _charger(db, bon_id, user)
    piece = db.get(PieceJointe, piece_id)
    if piece is None or piece.bon_id != bon.id:
        raise HTTPException(404, "Pièce jointe introuvable")
    return piece


@router.get("/bons/{bon_id}/pieces/{piece_id}")
def telecharger_piece(bon_id: int, piece_id: int, db: Session = Depends(get_db), user=Depends(utilisateur_courant)):
    piece = _charger_piece(db, bon_id, piece_id, user)
    chemin = pj.chemin_fichier(piece)
    if not chemin.exists():
        raise HTTPException(404, "Le fichier n'existe plus sur le disque.")
    ext = chemin.suffix.lower()
    afficher = ext in (".pdf", ".jpg", ".jpeg", ".png", ".gif", ".webp", ".txt")
    return FileResponse(chemin, filename=piece.nom_original,
                        content_disposition_type="inline" if afficher else "attachment")


@router.post("/bons/{bon_id}/pieces/{piece_id}/supprimer")
def supprimer_piece(bon_id: int, piece_id: int, request: Request, db: Session = Depends(get_db),
                    user=Depends(utilisateur_courant)):
    piece = _charger_piece(db, bon_id, piece_id, user)
    if not pj.peut_supprimer(piece, user):
        raise AccesRefuse()
    pj.supprimer(db, piece, user)
    db.commit()
    flash(request, "Pièce jointe supprimée.", "succes")
    return RedirectResponse(f"/bons/{bon_id}#pieces", status_code=303)
