"""Contrôle automatique de l'immatriculation : véhicule autorisé ou non pour le prestataire.

Les plaques marocaines s'écrivent « 96085-أ-59 » (n° – lettre – n° de préfecture). On compare
une forme normalisée : lettre arabe convertie en latin, sans espaces ni tirets, et remise dans
l'ordre « n° + lettre + préfecture » même si elle a été tapée à l'envers (« 59-أ-96085 »).
"""
import re
from dataclasses import dataclass

from app.models import BonSortie, Prestataire, VehiculeAutorise

LETTRES_ARABES = {
    "أ": "A", "ا": "A", "إ": "A", "آ": "A", "ب": "B", "د": "D", "ه": "H", "ة": "H", "و": "W",
    "ط": "T", "ت": "T", "ج": "J", "ي": "Y", "ى": "Y", "م": "M", "ك": "K", "ق": "Q", "ف": "F",
    "ل": "L", "ن": "N", "ر": "R", "س": "S", "ص": "S", "ع": "E", "ح": "H", "ز": "Z", "ش": "CH",
}
CHIFFRES_ARABES = str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "01234567890123456789")


def normaliser(immat: str | None) -> str:
    texte = (immat or "").translate(CHIFFRES_ARABES)
    texte = "".join(LETTRES_ARABES.get(c, c) for c in texte).upper()
    blocs = re.findall(r"[0-9]+|[A-Z]+", texte)
    # Plaque marocaine tapée à l'envers : préfecture (1-2 chiffres) – lettre – n° (3 chiffres ou plus)
    if (len(blocs) == 3 and blocs[0].isdigit() and blocs[1].isalpha() and blocs[2].isdigit()
            and len(blocs[0]) <= 2 < len(blocs[2])):
        blocs = [blocs[2], blocs[1], blocs[0]]
    return "".join(blocs)


_ARABE = re.compile(r"[\u0600-\u06FF]")


def affichage(immat: str | None) -> str:
    """Force l'affichage de gauche à droite : sinon « 96085-أ-59 » s'affiche « 96085-59-أ »."""
    immat = immat or ""
    return f"\u202d{immat}\u202c" if _ARABE.search(immat) else immat


def en_latin(immat: str | None) -> str:
    """« 96085-أ-59 » → « 96085-A-59 » (pour le PDF, dont la police n'a pas l'alphabet arabe)."""
    return "".join(LETTRES_ARABES.get(c, c) for c in (immat or "")).replace("\u202d", "").replace("\u202c", "")


def lire_liste(texte: str) -> list[tuple[str, str]]:
    """Une ligne par véhicule : « 96085-أ-59 ; Camion-citerne MAN » (description facultative)."""
    res, vus = [], set()
    for ligne in (texte or "").splitlines():
        immat, _, desc = ligne.partition(";")
        immat, desc = immat.strip(), desc.strip()
        if normaliser(immat) and normaliser(immat) not in vus:
            vus.add(normaliser(immat))
            res.append((immat, desc))
    return res


def trouver(prestataire: Prestataire | None, immat: str | None) -> VehiculeAutorise | None:
    cle = normaliser(immat)
    if not prestataire or not cle:
        return None
    return next((v for v in prestataire.vehicules if normaliser(v.immatriculation) == cle), None)


@dataclass
class Verification:
    etat: str          # "ok" (vert), "nok" (rouge) ou "inconnu" (gris : aucune liste saisie)
    message: str


def verifier(bon: BonSortie) -> Verification | None:
    """Contrôle réservé aux bons avec déchets dangereux (DD) : le véhicule doit figurer sur
    l'autorisation du prestataire. Pour les autres déchets, n'importe quel véhicule est accepté."""
    p = bon.prestataire
    if not bon.contient_dangereux or not p or not normaliser(bon.immatriculation):
        return None
    if not p.vehicules:
        return Verification("inconnu", f"Aucun véhicule autorisé n'est enregistré pour « {p.nom} » : "
                                       "ajoutez les véhicules de son autorisation (page Prestataires).")
    v = trouver(p, bon.immatriculation)
    if v:
        return Verification("ok", f"Véhicule autorisé pour « {p.nom} »" + (f" ({v.description})" if v.description else "") + ".")
    return Verification("nok", f"Le véhicule {affichage(bon.immatriculation)} ne figure pas sur l'autorisation de « {p.nom} ».")
