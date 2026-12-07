"""Exports Excel (.xlsx)."""
from io import BytesIO

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

from app.models import CATEGORIES, BonSortie
from app.services.workflow import STATUTS

ENTETE_FILL = PatternFill("solid", fgColor="0E3D7E")
DANGER_FILL = PatternFill("solid", fgColor="FDE2E2")


def _classeur(titre: str, entetes: list[str], lignes: list[list], largeurs: list[int],
              lignes_danger: set[int] = frozenset()) -> bytes:
    wb = Workbook()
    ws = wb.active
    ws.title = titre[:31]
    ws.append(entetes)
    for c in ws[1]:
        c.font = Font(bold=True, color="FFFFFF")
        c.fill = ENTETE_FILL
        c.alignment = Alignment(vertical="center", wrap_text=True)
    for i, ligne in enumerate(lignes, start=2):
        ws.append(ligne)
        if (i - 2) in lignes_danger:
            for c in ws[i]:
                c.fill = DANGER_FILL
    for i, w in enumerate(largeurs, start=1):
        ws.column_dimensions[get_column_letter(i)].width = w
    ws.freeze_panes = "A2"
    if lignes:
        ws.auto_filter.ref = ws.dimensions
    buf = BytesIO()
    wb.save(buf)
    return buf.getvalue()


def _hm(bon):
    return bon.heure_sortie.strftime("%H:%M") if bon.heure_sortie else ""


def export_registre(bons: list[BonSortie], type_dechet_id: int | None = None) -> bytes:
    """Registre des déchets : une ligne par déchet sorti."""
    entetes = ["N° bon", "Date", "Heure sortie", "Statut", "Service émetteur", "Demandeur", "Matricule",
               "Prestataire", "N° autorisation", "Transporteur", "Immatriculation", "Chauffeur",
               "Destination finale", "N° bordereau", "Déchet", "Catégorie", "Conditionnement",
               "Nb contenants", "Poids (kg)"]
    lignes, danger = [], set()
    for b in bons:
        for l in b.lignes:
            if type_dechet_id and l.type_dechet_id != type_dechet_id:
                continue
            if l.est_dangereux:
                danger.add(len(lignes))
            lignes.append([b.numero, b.date_sortie, _hm(b), STATUTS.get(b.statut), b.service.nom if b.service else "",
                           b.demandeur_nom, b.demandeur_matricule, b.prestataire.nom if b.prestataire else "",
                           b.num_autorisation_collecteur, b.transporteur, b.immatriculation, b.nom_chauffeur,
                           b.destination_libelle, b.num_bordereau_suivi, l.type_dechet.libelle,
                           CATEGORIES["DANGEREUX" if l.est_dangereux else "NON_DANGEREUX"], l.conditionnement,
                           l.nb_contenants, l.poids_kg])
    contenu = _classeur("Registre des déchets", entetes, lignes,
                        [14, 11, 8, 15, 14, 20, 10, 22, 16, 18, 14, 18, 14, 14, 26, 14, 20, 9, 11], danger)
    return _formater_dates(contenu, "B")


def export_bons(bons: list[BonSortie]) -> bytes:
    """Liste des bons : une ligne par bon."""
    entetes = ["N° bon", "Date", "Heure sortie", "Statut", "Service émetteur", "Demandeur", "Prestataire",
               "Immatriculation", "Chauffeur", "Destination finale", "Déchets", "Contient dangereux",
               "Poids total (kg)", "N° bordereau"]
    lignes, danger = [], set()
    for b in bons:
        if b.contient_dangereux:
            danger.add(len(lignes))
        lignes.append([b.numero, b.date_sortie, _hm(b), STATUTS.get(b.statut), b.service.nom if b.service else "",
                       b.demandeur_nom, b.prestataire.nom if b.prestataire else "", b.immatriculation,
                       b.nom_chauffeur, b.destination_libelle, ", ".join(l.type_dechet.libelle for l in b.lignes),
                       "Oui" if b.contient_dangereux else "Non", b.poids_total, b.num_bordereau_suivi])
    contenu = _classeur("Bons de sortie", entetes, lignes, [14, 11, 8, 15, 14, 20, 22, 14, 18, 14, 40, 10, 12, 14], danger)
    return _formater_dates(contenu, "B")


def _formater_dates(contenu: bytes, colonne: str) -> bytes:
    from openpyxl import load_workbook
    wb = load_workbook(BytesIO(contenu))
    ws = wb.active
    for c in ws[colonne][1:]:
        c.number_format = "DD/MM/YYYY"
    buf = BytesIO()
    wb.save(buf)
    return buf.getvalue()
