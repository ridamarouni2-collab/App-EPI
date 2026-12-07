"""Calcul des indicateurs du tableau de bord."""
from collections import defaultdict
from datetime import date

from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from app.config import DESTINATIONS_VALORISEES
from app.models import BonSortie, LigneBon
from app.services.workflow import STATUTS, STATUTS_SORTIS

MOIS = ["Janv.", "Févr.", "Mars", "Avr.", "Mai", "Juin", "Juil.", "Août", "Sept.", "Oct.", "Nov.", "Déc."]


def calculer(db: Session, annee: int) -> dict:
    bons = db.scalars(
        select(BonSortie)
        .options(selectinload(BonSortie.lignes).selectinload(LigneBon.type_dechet), selectinload(BonSortie.prestataire))
        .where(BonSortie.statut.in_(STATUTS_SORTIS),
               BonSortie.date_sortie >= date(annee, 1, 1), BonSortie.date_sortie <= date(annee, 12, 31))
    ).all()

    par_type_mois: dict[str, list[float]] = defaultdict(lambda: [0.0] * 12)
    dangereux = non_dangereux = valorise = total = 0.0
    par_prestataire: dict[str, float] = defaultdict(float)
    par_mois = [0.0] * 12
    for b in bons:
        m = b.date_sortie.month - 1
        for l in b.lignes:
            kg = l.poids_kg or 0
            total += kg
            par_mois[m] += kg
            par_type_mois[l.type_dechet.libelle][m] += kg
            if l.est_dangereux:
                dangereux += kg
            else:
                non_dangereux += kg
            if b.destination_finale in DESTINATIONS_VALORISEES:
                valorise += kg
            par_prestataire[b.prestataire.nom if b.prestataire else "—"] += kg

    types_tries = sorted(par_type_mois.items(), key=lambda kv: -sum(kv[1]))
    attente = dict(db.execute(select(BonSortie.statut, func.count()).group_by(BonSortie.statut)).all())

    return {
        "annee": annee,
        "mois": MOIS,
        "nb_sorties": len(bons),
        "total_kg": round(total, 1),
        "dangereux_kg": round(dangereux, 1),
        "non_dangereux_kg": round(non_dangereux, 1),
        "part_dangereux": round(100 * dangereux / total, 1) if total else 0,
        "taux_valorisation": round(100 * valorise / total, 1) if total else 0,
        "par_mois": [round(v, 1) for v in par_mois],
        "par_type": [{"libelle": k, "mois": [round(x, 1) for x in v], "total": round(sum(v), 1)} for k, v in types_tries],
        "top_prestataires": [{"nom": k, "kg": round(v, 1)} for k, v in
                             sorted(par_prestataire.items(), key=lambda kv: -kv[1])[:5]],
        "en_attente": [{"statut": s, "libelle": STATUTS[s], "nb": attente.get(s, 0)}
                       for s in ("BROUILLON", "VALIDE_HSE", "VALIDE_MAGASIN", "SORTIE_CONFIRMEE")],
    }
