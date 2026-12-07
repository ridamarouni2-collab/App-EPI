"""Paramètres de l'application.

Toutes les valeurs peuvent être remplacées par des variables d'environnement,
par exemple pour passer de SQLite à PostgreSQL :
    DATABASE_URL=postgresql+psycopg://user:motdepasse@serveur/dechets
"""
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

DATABASE_URL = os.getenv("DATABASE_URL", f"sqlite:///{BASE_DIR / 'data' / 'dechets.db'}")

# Clé utilisée pour signer le cookie de session : À CHANGER en production.
SECRET_KEY = os.getenv("SECRET_KEY", "changer-cette-cle-en-production")

LOGO_PATH = BASE_DIR / "app" / "static" / "img" / "logo_neuwerk.png"

NOM_SITE = "Neuwerk Maroc – Tanger"
PIED_DE_PAGE = "© 2026 Neuwerk Maroc – Tanger · Conçu par MAROUNI Rida – HSE Département"

# Alertes
JOURS_ALERTE_AUTORISATION = 30
HEURES_BON_BLOQUE = 48

# Destinations comptées dans le taux de valorisation.
# Ajouter "VENTE_REPRISE" ici si la vente-reprise doit compter comme valorisée.
DESTINATIONS_VALORISEES = ("RECYCLAGE", "VALORISATION")
