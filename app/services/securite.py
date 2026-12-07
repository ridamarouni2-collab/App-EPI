"""Chiffrement des mots de passe (PBKDF2, bibliothèque standard Python)."""
import hashlib
import hmac
import secrets

ITERATIONS = 200_000


def hacher_mot_de_passe(mot_de_passe: str) -> str:
    sel = secrets.token_hex(16)
    h = hashlib.pbkdf2_hmac("sha256", mot_de_passe.encode(), sel.encode(), ITERATIONS)
    return f"pbkdf2_sha256${ITERATIONS}${sel}${h.hex()}"


def verifier_mot_de_passe(mot_de_passe: str, stocke: str) -> bool:
    try:
        _, iterations, sel, h = stocke.split("$")
    except ValueError:
        return False
    calcule = hashlib.pbkdf2_hmac("sha256", mot_de_passe.encode(), sel.encode(), int(iterations))
    return hmac.compare_digest(calcule.hex(), h)
