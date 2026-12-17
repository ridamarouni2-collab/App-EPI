"""Paramètres de l'application.

Toutes les valeurs peuvent être remplacées par des variables d'environnement,
par exemple pour passer de SQLite à PostgreSQL :
    DATABASE_URL=postgresql+psycopg://user:motdepasse@serveur/dechets
"""
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

DATABASE_URL = os.getenv("DATABASE_URL", f"sqlite:///{BASE_DIR / 'data' / 'dechets.db'}")



def _cle_secrete() -> str:
    """Clé qui signe les cookies de session.

    Ordre : variable d'environnement SECRET_KEY, sinon fichier data/.secret_key,
    créé automatiquement avec une clé aléatoire propre à chaque installation.
    """
    if os.getenv("SECRET_KEY"):
        return os.environ["SECRET_KEY"]
    fichier = BASE_DIR / "data" / ".secret_key"
    if fichier.exists() and fichier.read_text().strip():
        return fichier.read_text().strip()
    import secrets
    fichier.parent.mkdir(parents=True, exist_ok=True)
    cle = secrets.token_hex(32)
    fichier.write_text(cle)
    return cle


SECRET_KEY = _cle_secrete()

LOGO_PATH = BASE_DIR / "app" / "static" / "img" / "logo_neuwerk.png"

NOM_SITE = "Neuwerk Maroc – Tanger"
PIED_DE_PAGE = "© 2026 Neuwerk Maroc – Tanger · Conçu par MAROUNI Rida – HSE Département"

# Alertes
JOURS_ALERTE_AUTORISATION = 30
HEURES_BON_BLOQUE = 48

# Destinations comptées dans le taux de valorisation.
# Ajouter "VENTE_REPRISE" ici si la vente-reprise doit compter comme valorisée.
DESTINATIONS_VALORISEES = ("RECYCLAGE", "VALORISATION")


# Pièces jointes (BSD, factures, photos…) : rangées hors du dossier « app » pour survivre aux mises à jour
DOSSIER_PIECES = Path(os.getenv("PIECES_DIR", str(BASE_DIR / "data" / "pieces_jointes")))
TAILLE_MAX_PIECE_MO = 15
EXTENSIONS_PIECES = (".pdf", ".jpg", ".jpeg", ".png", ".gif", ".webp", ".heic",
                     ".xlsx", ".xls", ".docx", ".doc", ".csv", ".txt", ".msg", ".eml")

# Certificat d'élimination attendu pour les bons sortis avec déchets dangereux ou destination « Élimination »
JOURS_ALERTE_CERTIFICAT = 30
