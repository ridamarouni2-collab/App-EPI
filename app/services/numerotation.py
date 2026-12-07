"""Numérotation des bons : BSD-0001/2026, remise à zéro chaque année."""
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models import BonSortie


def prochaine_sequence(db: Session, annee: int) -> int:
    dernier = db.scalar(select(func.max(BonSortie.sequence)).where(BonSortie.annee == annee))
    return (dernier or 0) + 1


def formater_numero(sequence: int, annee: int) -> str:
    return f"BSD-{sequence:04d}/{annee}"


def attribuer_numero(db: Session, bon: BonSortie, annee: int) -> None:
    """Attribue le prochain numéro libre de l'année.

    La contrainte d'unicité (annee, sequence) en base garantit qu'un même
    numéro ne peut jamais être donné deux fois.
    """
    seq = prochaine_sequence(db, annee)
    bon.annee = annee
    bon.sequence = seq
    bon.numero = formater_numero(seq, annee)
