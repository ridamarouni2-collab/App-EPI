"""Modèle de données (tables SQLAlchemy)."""
from datetime import date, datetime, time

from sqlalchemy import (Boolean, Column, Date, DateTime, Float, ForeignKey, Integer,
                        String, Table, Text, Time, UniqueConstraint)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base

# --- Valeurs possibles -------------------------------------------------------

ROLES = {
    "DEMANDEUR": "Demandeur",
    "HSE": "HSE (administrateur)",
    "MAGASIN": "Magasin / logistique",
    "GARDE": "Poste de garde",
    "LECTURE": "Lecture seule",
}

CATEGORIES = {"NON_DANGEREUX": "Non dangereux", "DANGEREUX": "Dangereux"}

DESTINATIONS = {
    "RECYCLAGE": "Recyclage",
    "VALORISATION": "Valorisation",
    "ELIMINATION": "Élimination",
    "VENTE_REPRISE": "Vente-reprise",
}

TYPES_PIECES = {
    "BSD": "BSD / bordereau de suivi",
    "FACTURE": "Facture",
    "PESEE": "Ticket de pesée",
    "CERTIFICAT": "Certificat d'élimination / valorisation",
    "PHOTO": "Photo",
    "AUTRE": "Autre document",
}

TYPES_DOCS_PRESTATAIRE = {
    "AUTORISATION": "Autorisation de collecte / transport",
    "CONTRAT": "Contrat",
    "ASSURANCE": "Attestation d'assurance",
    "AUTRE": "Autre document",
}

ROLES_SIGNATURE = {
    "DEMANDEUR": "Demandeur",
    "HSE": "Responsable HSE",
    "MAGASIN": "Magasin / logistique",
    "GARDE": "Agent de sécurité (poste de garde)",
    "CHAUFFEUR": "Prestataire / chauffeur",
}


def taille_lisible(octets: int) -> str:
    if octets >= 1024 * 1024:
        return f"{octets / 1024 / 1024:.1f} Mo".replace(".", ",")
    return f"{max(1, round(octets / 1024))} Ko"


def maintenant() -> datetime:
    return datetime.now().replace(microsecond=0)


# --- Référentiels -------------------------------------------------------------

class Service(Base):
    __tablename__ = "service"
    id: Mapped[int] = mapped_column(primary_key=True)
    nom: Mapped[str] = mapped_column(String(100), unique=True)
    actif: Mapped[bool] = mapped_column(Boolean, default=True)


class Utilisateur(Base):
    __tablename__ = "utilisateur"
    id: Mapped[int] = mapped_column(primary_key=True)
    nom: Mapped[str] = mapped_column(String(150))
    matricule: Mapped[str] = mapped_column(String(50), default="")
    identifiant: Mapped[str] = mapped_column(String(50), unique=True)
    mot_de_passe_hash: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(String(20))
    service_id: Mapped[int | None] = mapped_column(ForeignKey("service.id"), nullable=True)
    actif: Mapped[bool] = mapped_column(Boolean, default=True)

    service: Mapped[Service | None] = relationship()

    @property
    def role_libelle(self) -> str:
        return ROLES.get(self.role, self.role)


prestataire_type_dechet = Table(
    "prestataire_type_dechet",
    Base.metadata,
    Column("prestataire_id", ForeignKey("prestataire.id"), primary_key=True),
    Column("type_dechet_id", ForeignKey("type_dechet.id"), primary_key=True),
)


class TypeDechet(Base):
    __tablename__ = "type_dechet"
    id: Mapped[int] = mapped_column(primary_key=True)
    libelle: Mapped[str] = mapped_column(String(150), unique=True)
    categorie: Mapped[str] = mapped_column(String(20), default="NON_DANGEREUX")
    conditionnement_defaut: Mapped[str] = mapped_column(String(150), default="")
    destination_defaut: Mapped[str] = mapped_column(String(150), default="")
    code_dechet: Mapped[str] = mapped_column(String(50), default="")
    ordre: Mapped[int] = mapped_column(Integer, default=0)
    actif: Mapped[bool] = mapped_column(Boolean, default=True)

    @property
    def est_dangereux(self) -> bool:
        return self.categorie == "DANGEREUX"


class Prestataire(Base):
    __tablename__ = "prestataire"
    id: Mapped[int] = mapped_column(primary_key=True)
    nom: Mapped[str] = mapped_column(String(150), unique=True)
    contact: Mapped[str] = mapped_column(String(150), default="")
    telephone: Mapped[str] = mapped_column(String(50), default="")
    email: Mapped[str] = mapped_column(String(150), default="")
    num_autorisation: Mapped[str] = mapped_column(String(100), default="")
    date_expiration_autorisation: Mapped[date | None] = mapped_column(Date, nullable=True)
    autorise_dangereux: Mapped[bool] = mapped_column(Boolean, default=False)
    actif: Mapped[bool] = mapped_column(Boolean, default=True)

    types_acceptes: Mapped[list[TypeDechet]] = relationship(secondary=prestataire_type_dechet)
    vehicules: Mapped[list["VehiculeAutorise"]] = relationship(
        back_populates="prestataire", cascade="all, delete-orphan", order_by="VehiculeAutorise.id")
    documents: Mapped[list["DocumentPrestataire"]] = relationship(
        back_populates="prestataire", cascade="all, delete-orphan", order_by="DocumentPrestataire.id")

    @property
    def autorisations(self) -> list["DocumentPrestataire"]:
        return [d for d in self.documents if d.type_doc == "AUTORISATION"]

    def autorisation_valide(self, jour: date) -> bool:
        return self.date_expiration_autorisation is not None and self.date_expiration_autorisation >= jour


# --- Bon de sortie ---------------------------------------------------------------

class BonSortie(Base):
    __tablename__ = "bon_sortie"
    __table_args__ = (UniqueConstraint("annee", "sequence", name="uq_bon_annee_sequence"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    numero: Mapped[str] = mapped_column(String(20), unique=True)
    annee: Mapped[int] = mapped_column(Integer)
    sequence: Mapped[int] = mapped_column(Integer)
    date_sortie: Mapped[date] = mapped_column(Date)
    heure_sortie: Mapped[time | None] = mapped_column(Time, nullable=True)
    statut: Mapped[str] = mapped_column(String(20), default="BROUILLON", index=True)

    service_id: Mapped[int | None] = mapped_column(ForeignKey("service.id"), nullable=True)
    demandeur_id: Mapped[int | None] = mapped_column(ForeignKey("utilisateur.id"), nullable=True)
    demandeur_nom: Mapped[str] = mapped_column(String(150), default="")
    demandeur_matricule: Mapped[str] = mapped_column(String(50), default="")

    prestataire_id: Mapped[int | None] = mapped_column(ForeignKey("prestataire.id"), nullable=True)
    num_autorisation_collecteur: Mapped[str] = mapped_column(String(100), default="")
    transporteur: Mapped[str] = mapped_column(String(150), default="")
    immatriculation: Mapped[str] = mapped_column(String(50), default="", index=True)
    nom_chauffeur: Mapped[str] = mapped_column(String(150), default="")
    destination_finale: Mapped[str] = mapped_column(String(20), default="")
    num_bordereau_suivi: Mapped[str] = mapped_column(String(100), default="")
    observations: Mapped[str] = mapped_column(Text, default="")

    cree_le: Mapped[datetime] = mapped_column(DateTime, default=maintenant)
    modifie_le: Mapped[datetime] = mapped_column(DateTime, default=maintenant, onupdate=maintenant)
    statut_depuis: Mapped[datetime] = mapped_column(DateTime, default=maintenant)

    service: Mapped[Service | None] = relationship()
    demandeur: Mapped[Utilisateur | None] = relationship()
    prestataire: Mapped[Prestataire | None] = relationship()
    lignes: Mapped[list["LigneBon"]] = relationship(
        back_populates="bon", cascade="all, delete-orphan", order_by="LigneBon.id")
    signatures: Mapped[list["Signature"]] = relationship(
        back_populates="bon", cascade="all, delete-orphan", order_by="Signature.id")
    historique: Mapped[list["Historique"]] = relationship(
        back_populates="bon", cascade="all, delete-orphan", order_by="Historique.id")
    pieces: Mapped[list["PieceJointe"]] = relationship(
        back_populates="bon", cascade="all, delete-orphan", order_by="PieceJointe.id")

    @property
    def contient_dangereux(self) -> bool:
        return any(l.est_dangereux for l in self.lignes)

    @property
    def poids_total(self) -> float:
        return round(sum(l.poids_kg or 0 for l in self.lignes), 3)

    def signature(self, role: str) -> "Signature | None":
        for s in self.signatures:
            if s.role_signataire == role:
                return s
        return None

    @property
    def destination_libelle(self) -> str:
        return DESTINATIONS.get(self.destination_finale, "")


class LigneBon(Base):
    __tablename__ = "ligne_bon"
    id: Mapped[int] = mapped_column(primary_key=True)
    bon_id: Mapped[int] = mapped_column(ForeignKey("bon_sortie.id"))
    type_dechet_id: Mapped[int] = mapped_column(ForeignKey("type_dechet.id"))
    conditionnement: Mapped[str] = mapped_column(String(150), default="")
    nb_contenants: Mapped[int | None] = mapped_column(Integer, nullable=True)
    poids_kg: Mapped[float | None] = mapped_column(Float, nullable=True)
    est_dangereux: Mapped[bool] = mapped_column(Boolean, default=False)

    bon: Mapped[BonSortie] = relationship(back_populates="lignes")
    type_dechet: Mapped[TypeDechet] = relationship()


class Signature(Base):
    __tablename__ = "signature"
    id: Mapped[int] = mapped_column(primary_key=True)
    bon_id: Mapped[int] = mapped_column(ForeignKey("bon_sortie.id"))
    role_signataire: Mapped[str] = mapped_column(String(20))
    nom: Mapped[str] = mapped_column(String(150))
    date_heure: Mapped[datetime] = mapped_column(DateTime, default=maintenant)
    image_png: Mapped[str] = mapped_column(Text)  # data URL base64 "data:image/png;base64,..."
    utilisateur_id: Mapped[int | None] = mapped_column(ForeignKey("utilisateur.id"), nullable=True)

    bon: Mapped[BonSortie] = relationship(back_populates="signatures")

    @property
    def role_libelle(self) -> str:
        return ROLES_SIGNATURE.get(self.role_signataire, self.role_signataire)


class Historique(Base):
    __tablename__ = "historique"
    id: Mapped[int] = mapped_column(primary_key=True)
    bon_id: Mapped[int] = mapped_column(ForeignKey("bon_sortie.id"))
    utilisateur_id: Mapped[int | None] = mapped_column(ForeignKey("utilisateur.id"), nullable=True)
    utilisateur_nom: Mapped[str] = mapped_column(String(150), default="")
    action: Mapped[str] = mapped_column(String(100))
    ancien_statut: Mapped[str] = mapped_column(String(20), default="")
    nouveau_statut: Mapped[str] = mapped_column(String(20), default="")
    commentaire: Mapped[str] = mapped_column(Text, default="")
    date_heure: Mapped[datetime] = mapped_column(DateTime, default=maintenant)

    bon: Mapped[BonSortie] = relationship(back_populates="historique")


class PieceJointe(Base):
    """Fichier joint à un bon (BSD, facture, ticket de pesée, photo…). Le fichier est sur le disque."""
    __tablename__ = "piece_jointe"
    id: Mapped[int] = mapped_column(primary_key=True)
    bon_id: Mapped[int] = mapped_column(ForeignKey("bon_sortie.id"), index=True)
    type_doc: Mapped[str] = mapped_column(String(20), default="AUTRE")
    nom_original: Mapped[str] = mapped_column(String(255))
    chemin: Mapped[str] = mapped_column(String(255))  # relatif au dossier des pièces jointes
    taille: Mapped[int] = mapped_column(Integer, default=0)
    utilisateur_id: Mapped[int | None] = mapped_column(ForeignKey("utilisateur.id"), nullable=True)
    utilisateur_nom: Mapped[str] = mapped_column(String(150), default="")
    date_ajout: Mapped[datetime] = mapped_column(DateTime, default=maintenant)

    bon: Mapped[BonSortie] = relationship(back_populates="pieces")

    @property
    def type_libelle(self) -> str:
        return TYPES_PIECES.get(self.type_doc, self.type_doc)

    @property
    def taille_lisible(self) -> str:
        return taille_lisible(self.taille)


class VehiculeAutorise(Base):
    """Véhicule figurant sur l'autorisation de collecte / transport du prestataire."""
    __tablename__ = "vehicule_autorise"
    id: Mapped[int] = mapped_column(primary_key=True)
    prestataire_id: Mapped[int] = mapped_column(ForeignKey("prestataire.id"), index=True)
    immatriculation: Mapped[str] = mapped_column(String(50))
    description: Mapped[str] = mapped_column(String(150), default="")

    prestataire: Mapped[Prestataire] = relationship(back_populates="vehicules")


class DocumentPrestataire(Base):
    """Document du prestataire (autorisation scannée, contrat, assurance…). Le fichier est sur le disque."""
    __tablename__ = "document_prestataire"
    id: Mapped[int] = mapped_column(primary_key=True)
    prestataire_id: Mapped[int] = mapped_column(ForeignKey("prestataire.id"), index=True)
    type_doc: Mapped[str] = mapped_column(String(20), default="AUTORISATION")
    nom_original: Mapped[str] = mapped_column(String(255))
    chemin: Mapped[str] = mapped_column(String(255))  # relatif au dossier des pièces jointes
    taille: Mapped[int] = mapped_column(Integer, default=0)
    utilisateur_nom: Mapped[str] = mapped_column(String(150), default="")
    date_ajout: Mapped[datetime] = mapped_column(DateTime, default=maintenant)

    prestataire: Mapped[Prestataire] = relationship(back_populates="documents")

    @property
    def type_libelle(self) -> str:
        return TYPES_DOCS_PRESTATAIRE.get(self.type_doc, self.type_doc)

    @property
    def taille_lisible(self) -> str:
        return taille_lisible(self.taille)
