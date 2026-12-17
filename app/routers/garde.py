"""Vue mobile du poste de garde : recherche par n° ou immatriculation, confirmation de sortie."""
from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import BonSortie
from app.services import vehicules
from app.services import workflow as wf
from app.web import exige_roles, rendre

router = APIRouter()


@router.get("/garde")
def recherche(request: Request, q: str = "", db: Session = Depends(get_db), user=Depends(exige_roles("GARDE", "HSE"))):
    q = q.strip()
    if q:
        motif = f"%{q.replace(' ', '')}%"
        bons = db.scalars(select(BonSortie).where(
            or_(BonSortie.numero.ilike(f"%{q}%"), BonSortie.immatriculation.ilike(f"%{q}%"),
                BonSortie.immatriculation.ilike(motif)),
            BonSortie.statut != wf.ANNULE).order_by(BonSortie.date_sortie.desc()).limit(20)).all()
        # Plaques écrites autrement (« 96085A59 » pour « 96085-أ-59 ») : comparaison normalisée
        cle = vehicules.normaliser(q)
        if cle and len(cle) >= 3:
            deja = {b.id for b in bons}
            recents = db.scalars(select(BonSortie).where(BonSortie.statut.in_(
                (wf.VALIDE_HSE, wf.VALIDE_MAGASIN, *wf.STATUTS_SORTIS))).order_by(BonSortie.date_sortie.desc()).limit(500))
            bons += [b for b in recents if b.id not in deja and cle in vehicules.normaliser(b.immatriculation)][:20]
    else:
        # Par défaut : les bons prêts à sortir
        bons = db.scalars(select(BonSortie).where(BonSortie.statut == wf.VALIDE_MAGASIN)
                          .order_by(BonSortie.date_sortie)).all()
    cartes = [{"bon": b, "motifs": wf.controles_confirmation_garde(b) if b.statut not in wf.STATUTS_SORTIS else []}
              for b in bons]
    return rendre(request, "garde/recherche.html", user, q=q, cartes=cartes)


@router.get("/garde/{bon_id}")
def fiche(bon_id: int, request: Request, db: Session = Depends(get_db), user=Depends(exige_roles("GARDE", "HSE"))):
    bon = db.get(BonSortie, bon_id)
    if bon is None or bon.statut == wf.ANNULE:
        raise HTTPException(404, "Bon introuvable")
    motifs = wf.controles_confirmation_garde(bon) if bon.statut not in wf.STATUTS_SORTIS else []
    return rendre(request, "garde/fiche.html", user, bon=bon, motifs=motifs)
