"""Registre des déchets, tableau de bord et alertes."""
from datetime import date

from fastapi import APIRouter, Depends, Request
from fastapi.responses import Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import BonSortie, Prestataire, Service, TypeDechet
from app.services import alertes as al
from app.services.bons import Filtres, requete_bons
from app.services.excel import export_registre
from app.services.indicateurs import calculer
from app.services.workflow import STATUTS_SORTIS
from app.web import exige_roles, rendre

router = APIRouter()
CONSULTATION = exige_roles("HSE", "MAGASIN", "LECTURE")


def _registre(db: Session, params) -> tuple[Filtres, list[BonSortie]]:
    """Par défaut, le registre ne contient que les déchets réellement sortis."""
    f = Filtres.depuis(params)
    stmt = requete_bons(f)
    if not f.statut:
        stmt = stmt.where(BonSortie.statut.in_(STATUTS_SORTIS))
    return f, list(db.scalars(stmt).all())


@router.get("/registre")
def registre(request: Request, db: Session = Depends(get_db), user=Depends(CONSULTATION)):
    f, bons = _registre(db, request.query_params)
    lignes = [(b, l) for b in bons for l in b.lignes
              if not f.type_dechet_id or l.type_dechet_id == f.type_dechet_id]
    return rendre(request, "registre.html", user, f=f, lignes=lignes,
                  total_kg=sum(l.poids_kg or 0 for _, l in lignes),
                  tous_types=db.scalars(select(TypeDechet).order_by(TypeDechet.ordre)).all(),
                  tous_prestataires=db.scalars(select(Prestataire).order_by(Prestataire.nom)).all(),
                  tous_services=db.scalars(select(Service).order_by(Service.id)).all())


@router.get("/registre/export.xlsx")
def registre_excel(request: Request, db: Session = Depends(get_db), user=Depends(CONSULTATION)):
    f, bons = _registre(db, request.query_params)
    return Response(export_registre(bons, f.type_dechet_id),
                    media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    headers={"Content-Disposition": f'attachment; filename="registre_dechets_{date.today():%Y%m%d}.xlsx"'})


@router.get("/tableau-de-bord")
def tableau_de_bord(request: Request, annee: int | None = None, db: Session = Depends(get_db),
                    user=Depends(CONSULTATION)):
    annee = annee or date.today().year
    return rendre(request, "tableau_de_bord.html", user, ind=calculer(db, annee),
                  annees=list(range(date.today().year, date.today().year - 5, -1)),
                  autorisations=al.autorisations_a_surveiller(db), bloques=al.bons_bloques(db),
                  certificats=al.certificats_manquants(db))


@router.get("/alertes")
def alertes(request: Request, db: Session = Depends(get_db), user=Depends(CONSULTATION)):
    return rendre(request, "alertes.html", user, autorisations=al.autorisations_a_surveiller(db),
                  bloques=al.bons_bloques(db),
                  certificats=al.certificats_manquants(db))
