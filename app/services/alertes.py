"""Alertes : autorisations bientôt expirées, bons bloqués."""
from datetime import date, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from app.config import JOURS_ALERTE_AUTORISATION, JOURS_ALERTE_CERTIFICAT
from app.models import BonSortie, LigneBon, Prestataire, maintenant
from app.services.workflow import (BROUILLON, STATUTS_EN_COURS, STATUTS_SORTIS, est_bloque_depuis_trop_longtemps,
                                   motifs_blocage)


def autorisations_a_surveiller(db: Session, jour: date | None = None) -> list[dict]:
    """Prestataires actifs dont l'autorisation expire dans moins de 30 jours (ou a expiré)."""
    jour = jour or date.today()
    limite = jour + timedelta(days=JOURS_ALERTE_AUTORISATION)
    res = []
    for p in db.scalars(select(Prestataire).where(Prestataire.actif.is_(True)).order_by(Prestataire.nom)):
        exp = p.date_expiration_autorisation
        if exp is None:
            res.append({"prestataire": p, "jours": None, "expire": True})
        elif exp < limite:
            res.append({"prestataire": p, "jours": (exp - jour).days, "expire": exp < jour})
    return sorted(res, key=lambda r: (r["jours"] is not None, r["jours"] or 0))


def bons_bloques(db: Session, a: datetime | None = None) -> list[dict]:
    """Bons restés plus de 48 h au même statut (brouillon → validé magasin),
    et bons déjà validés qu'une règle bloque désormais (ex. autorisation expirée)."""
    a = a or maintenant()
    bons = db.scalars(select(BonSortie)
                      .options(selectinload(BonSortie.lignes).selectinload(LigneBon.type_dechet),
                               selectinload(BonSortie.prestataire), selectinload(BonSortie.signatures))
                      .where(BonSortie.statut.in_(STATUTS_EN_COURS)).order_by(BonSortie.statut_depuis)).all()
    res = []
    for b in bons:
        motifs = motifs_blocage(b, a.date())
        trop_long = est_bloque_depuis_trop_longtemps(b, a)
        if trop_long or (motifs and b.statut != BROUILLON):
            heures = int((a - b.statut_depuis).total_seconds() // 3600)
            res.append({"bon": b, "heures": heures, "motifs": motifs})
    return res


def certificats_manquants(db: Session, jour: date | None = None) -> list[dict]:
    """Bons sortis depuis plus de 30 jours (déchets dangereux ou élimination) sans certificat d'élimination."""
    from app.services.pieces import certificat_attendu, certificats
    jour = jour or date.today()
    bons = db.scalars(select(BonSortie)
                      .options(selectinload(BonSortie.lignes), selectinload(BonSortie.pieces),
                               selectinload(BonSortie.prestataire))
                      .where(BonSortie.statut.in_(STATUTS_SORTIS),
                             BonSortie.date_sortie <= jour - timedelta(days=JOURS_ALERTE_CERTIFICAT))
                      .order_by(BonSortie.date_sortie)).all()
    return [{"bon": b, "jours": (jour - b.date_sortie).days} for b in bons
            if certificat_attendu(b) and not certificats(b)]


def nombre_alertes(db: Session) -> int:
    return len(autorisations_a_surveiller(db)) + len(bons_bloques(db)) + len(certificats_manquants(db))
