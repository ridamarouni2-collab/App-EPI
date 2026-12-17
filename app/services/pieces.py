"""Pièces jointes des bons : enregistrement sur le disque, droits, suppression."""
import re
import uuid
from pathlib import Path

from sqlalchemy.orm import Session

from app import config
from app.models import TYPES_PIECES, BonSortie, PieceJointe, Utilisateur
from app.services import workflow as wf


class PieceRefusee(Exception):
    pass


def dossier() -> Path:
    return config.DOSSIER_PIECES


def peut_joindre(bon: BonSortie, user: Utilisateur) -> bool:
    """Tout utilisateur qui voit le bon peut joindre un document, sauf le rôle « Lecture »
    (on peut joindre une facture même après la clôture)."""
    return user.role != "LECTURE" and bon.statut != wf.ANNULE and wf.peut_voir(bon, user)


def peut_supprimer(piece: PieceJointe, user: Utilisateur) -> bool:
    if user.role == "HSE":
        return True
    return piece.utilisateur_id == user.id and piece.bon.statut != wf.CLOTURE


def _nom_propre(nom: str) -> str:
    nom = Path(nom.replace("\\", "/")).name.strip() or "document"
    return re.sub(r'[\x00-\x1f<>:"/\\|?*]', "_", nom)[:200]


def ajouter(db: Session, bon: BonSortie, user: Utilisateur, type_doc: str, nom_fichier: str, flux) -> PieceJointe:
    """`flux` : objet fichier (lecture binaire). Lève PieceRefusee avec un message en français."""
    if type_doc not in TYPES_PIECES:
        type_doc = "AUTRE"
    nom = _nom_propre(nom_fichier or "")
    ext = Path(nom).suffix.lower()
    if not nom_fichier:
        raise PieceRefusee("Choisissez un fichier à joindre.")
    if ext not in config.EXTENSIONS_PIECES:
        raise PieceRefusee(f"Type de fichier « {ext or 'sans extension'} » non accepté. Formats acceptés : "
                           + ", ".join(e.lstrip(".").upper() for e in config.EXTENSIONS_PIECES) + ".")
    max_octets = config.TAILLE_MAX_PIECE_MO * 1024 * 1024
    relatif = Path(str(bon.annee)) / str(bon.id) / f"{uuid.uuid4().hex}{ext}"
    cible = dossier() / relatif
    cible.parent.mkdir(parents=True, exist_ok=True)
    taille = 0
    try:
        with open(cible, "wb") as sortie:
            while bloc := flux.read(1024 * 1024):
                taille += len(bloc)
                if taille > max_octets:
                    raise PieceRefusee(f"Fichier trop lourd (maximum {config.TAILLE_MAX_PIECE_MO} Mo).")
                sortie.write(bloc)
        if taille == 0:
            raise PieceRefusee("Le fichier est vide.")
    except BaseException:
        cible.unlink(missing_ok=True)
        raise
    piece = PieceJointe(type_doc=type_doc, nom_original=nom, chemin=relatif.as_posix(), taille=taille,
                        utilisateur_id=user.id, utilisateur_nom=user.nom)
    bon.pieces.append(piece)
    wf.journaliser(db, bon, user, "Pièce jointe ajoutée", commentaire=f"{piece.type_libelle} : {nom}")
    return piece


def chemin_fichier(piece: PieceJointe) -> Path:
    return dossier() / piece.chemin


def supprimer(db: Session, piece: PieceJointe, user: Utilisateur) -> None:
    bon = piece.bon
    wf.journaliser(db, bon, user, "Pièce jointe supprimée", commentaire=f"{piece.type_libelle} : {piece.nom_original}")
    chemin_fichier(piece).unlink(missing_ok=True)
    bon.pieces.remove(piece)
    db.delete(piece)


# --- Certificat d'élimination ------------------------------------------------------

def certificats(bon: BonSortie) -> list[PieceJointe]:
    return [p for p in bon.pieces if p.type_doc == "CERTIFICAT"]


def certificat_attendu(bon: BonSortie) -> bool:
    """Certificat exigé pour un bon sorti contenant des déchets dangereux ou envoyé en élimination."""
    return bon.statut in wf.STATUTS_SORTIS and (bon.contient_dangereux or bon.destination_finale == "ELIMINATION")
