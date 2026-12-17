"""Génération du « Bon de sortie des déchets » en PDF, format A5 portrait."""
import base64
from io import BytesIO

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A5
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.lib.utils import ImageReader
from reportlab.platypus import Image, Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

from app.config import LOGO_PATH, PIED_DE_PAGE
from app.models import DESTINATIONS, BonSortie, TypeDechet
from app.services.vehicules import en_latin
from app.services.workflow import STATUTS, fmt_date

LARGEUR, HAUTEUR = A5
MARGE = 8 * mm
UTILE = LARGEUR - 2 * MARGE

BLEU = colors.HexColor("#0e3d7e")
GRIS_TITRE = colors.HexColor("#dfe6f0")
GRIS_LIGNE = colors.HexColor("#8a94a6")
ROUGE_CLAIR = colors.HexColor("#fde2e2")

S_NORMAL = ParagraphStyle("n", fontName="Helvetica", fontSize=7, leading=8.5)
S_GRAS = ParagraphStyle("g", parent=S_NORMAL, fontName="Helvetica-Bold")
S_CENTRE = ParagraphStyle("c", parent=S_NORMAL, alignment=TA_CENTER)
S_CENTRE_GRAS = ParagraphStyle("cg", parent=S_GRAS, alignment=TA_CENTER)
S_SECTION = ParagraphStyle("s", fontName="Helvetica-Bold", fontSize=7.5, leading=9, textColor=BLEU)


def _p(texte, style=S_NORMAL):
    from xml.sax.saxutils import escape
    return Paragraph(escape(str(texte or "")).replace("\n", "<br/>"), style)


def _section(titre: str) -> Table:
    t = Table([[Paragraph(titre, S_SECTION)]], colWidths=[UTILE])
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), GRIS_TITRE),
                           ("TOPPADDING", (0, 0), (-1, -1), 1.5), ("BOTTOMPADDING", (0, 0), (-1, -1), 1.5)]))
    return t


def _grille(t: Table, extra=()) -> Table:
    t.setStyle(TableStyle([
        ("GRID", (0, 0), (-1, -1), 0.4, GRIS_LIGNE),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 1.2), ("BOTTOMPADDING", (0, 0), (-1, -1), 1.2),
        ("LEFTPADDING", (0, 0), (-1, -1), 2), ("RIGHTPADDING", (0, 0), (-1, -1), 2),
        *extra]))
    return t


def _case(cochee: bool) -> str:
    return "[X]" if cochee else "[  ]"


def _fmt_kg(v) -> str:
    if v is None:
        return ""
    texte = f"{v:,.3f}".rstrip("0")  # jusqu'à 3 décimales (précision au gramme), au moins 1
    if texte.endswith("."):
        texte += "0"
    return texte.replace(",", " ").replace(".", ",")


def _image_signature(data_url: str):
    try:
        brut = base64.b64decode(data_url.split(",", 1)[1])
        lecteur = ImageReader(BytesIO(brut))
        lw, lh = lecteur.getSize()
        h = 14 * mm
        w = min(h * lw / lh, UTILE / 5 - 4)
        return Image(BytesIO(brut), width=w, height=w * lh / lw)
    except Exception:
        return _p("(signature illisible)", S_CENTRE)


def _dessiner_page(bon: BonSortie | None):
    def dessiner(c, doc):
        c.saveState()
        haut = HAUTEUR - MARGE
        # Logo en haut à gauche
        if LOGO_PATH.exists():
            img = ImageReader(str(LOGO_PATH))
            lw, lh = img.getSize()
            h = 10 * mm
            c.drawImage(img, MARGE, haut - h, width=h * lw / lh, height=h, mask="auto")
        else:
            c.setFont("Helvetica-Bold", 16)
            c.setFillColor(BLEU)
            c.drawString(MARGE, haut - 8 * mm, "neuwerk")
        # Titre à droite
        c.setFillColor(BLEU)
        c.setFont("Helvetica-Bold", 11)
        c.drawRightString(LARGEUR - MARGE, haut - 4.5 * mm, "BON DE SORTIE DES DÉCHETS")
        c.setFont("Helvetica", 7)
        c.setFillColor(colors.black)
        c.drawRightString(LARGEUR - MARGE, haut - 8.5 * mm, "Neuwerk Maroc – Tanger · Département HSE")
        c.setStrokeColor(BLEU)
        c.setLineWidth(1)
        c.line(MARGE, haut - 12 * mm, LARGEUR - MARGE, haut - 12 * mm)
        # Filigrane pour les bons non valables
        if bon is not None and bon.statut in ("BROUILLON", "ANNULE"):
            c.saveState()
            c.setFillColor(colors.Color(0.8, 0.1, 0.1, alpha=0.12))
            c.setFont("Helvetica-Bold", 54)
            c.translate(LARGEUR / 2, HAUTEUR / 2)
            c.rotate(40)
            c.drawCentredString(0, 0, STATUTS[bon.statut].upper())
            c.restoreState()
        # Pied de page
        c.setFont("Helvetica", 6)
        c.setFillColor(colors.HexColor("#555555"))
        c.drawCentredString(LARGEUR / 2, 5 * mm, PIED_DE_PAGE)
        c.restoreState()
    return dessiner


def generer_pdf_vierge(types: list[TypeDechet]) -> bytes:
    """Bon de sortie vierge (sans numéro ni données), à imprimer et remplir à la main."""
    return generer_pdf_bon(None, types)


def generer_pdf_bon(bon: BonSortie | None, types: list[TypeDechet]) -> bytes:
    """`types` : types de déchets actifs, pour afficher toutes les cases comme le papier.
    Avec `bon=None`, produit un bon vierge à remplir à la main."""
    vierge = bon is None
    buf = BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=A5, leftMargin=MARGE, rightMargin=MARGE,
                            topMargin=MARGE + 14 * mm, bottomMargin=10 * mm,
                            title="Bon de sortie vierge" if vierge else f"Bon de sortie {bon.numero}",
                            author="Neuwerk Maroc – HSE")
    story = []
    champ = (lambda v: "") if vierge else (lambda v: v)

    # --- En-tête : n°, date, heure
    if vierge:
        cellules = [_p("N° : BSD-______/______", S_GRAS), _p("Date : ___/___/______"),
                    _p("Heure de sortie : ___h___"), _p("Visa HSE :")]
    else:
        heure = bon.heure_sortie.strftime("%H:%M") if bon.heure_sortie else "___h___"
        cellules = [_p(f"N° : {bon.numero}", S_GRAS), _p(f"Date : {fmt_date(bon.date_sortie)}"),
                    _p(f"Heure de sortie : {heure}"), _p(f"Statut : {STATUTS.get(bon.statut, bon.statut)}")]
    entete = Table([cellules], colWidths=[UTILE * 0.28, UTILE * 0.22, UTILE * 0.25, UTILE * 0.25],
                   rowHeights=[6 * mm] if vierge else None)
    story += [_grille(entete), Spacer(1, 2 * mm)]
    corrections = [] if vierge else [h for h in bon.historique if h.action.startswith("Correction après sortie")]
    if corrections:
        h = corrections[-1]
        story += [_p(f"Bon corrigé après sortie le {h.date_heure.strftime('%d/%m/%Y %H:%M')} par {h.utilisateur_nom}"
                     f"{f' ({len(corrections)} corrections)' if len(corrections) > 1 else ''} – détail dans l'historique de l'application.",
                     ParagraphStyle("corr", parent=S_NORMAL, fontSize=6.5, textColor=colors.HexColor("#b45309"))),
                  Spacer(1, 1.5 * mm)]

    # --- 1. Informations générales
    story.append(_section("1. INFORMATIONS GÉNÉRALES"))
    if vierge:
        demandeur = ""
        dest = "   ".join(f"{_case(False)} {v}" for v in DESTINATIONS.values())
    else:
        demandeur = bon.demandeur_nom + (f" (mat. {bon.demandeur_matricule})" if bon.demandeur_matricule else "")
        dest = "   ".join(f"{_case(bon.destination_finale == k)} {v}" for k, v in DESTINATIONS.items())
    c1, c2 = UTILE * 0.2, UTILE * 0.3
    infos = Table([
        [_p("Service émetteur", S_GRAS), _p("" if vierge or not bon.service else bon.service.nom),
         _p("Demandeur", S_GRAS), _p(demandeur)],
        [_p("Prestataire", S_GRAS), _p("" if vierge or not bon.prestataire else bon.prestataire.nom),
         _p("N° autorisation collecteur", S_GRAS), _p(champ(bon and bon.num_autorisation_collecteur))],
        [_p("Transporteur", S_GRAS), _p(champ(bon and bon.transporteur)),
         _p("Immatriculation", S_GRAS), _p(champ(bon and en_latin(bon.immatriculation)))],
        [_p("Chauffeur", S_GRAS), _p(champ(bon and bon.nom_chauffeur)),
         _p("N° bordereau de suivi", S_GRAS), _p(champ(bon and bon.num_bordereau_suivi))],
        [_p("Destination finale", S_GRAS), _p(dest), "", ""],
    ], colWidths=[c1, c2, c1, c2], rowHeights=[6 * mm] * 4 + [None] if vierge else None)
    story += [_grille(infos, [("SPAN", (1, 4), (3, 4))]), Spacer(1, 2 * mm)]

    # --- 2. Détail des déchets
    story.append(_section("2. DÉTAIL DES DÉCHETS"))
    lignes_bon = [] if vierge else bon.lignes
    lignes = {l.type_dechet_id: l for l in lignes_bon}
    affiches = list(types) + [l.type_dechet for l in lignes_bon if l.type_dechet_id not in {t.id for t in types}]
    data = [[_p("", S_CENTRE_GRAS), _p("Déchet", S_GRAS), _p("Cat.", S_CENTRE_GRAS),
             _p("Conditionnement", S_GRAS), _p("Nb cont.", S_CENTRE_GRAS), _p("Poids réel (kg)", S_CENTRE_GRAS)]]
    style_lignes = [("BACKGROUND", (0, 0), (-1, 0), GRIS_TITRE)]
    for i, t in enumerate(affiches, start=1):
        l = lignes.get(t.id)
        data.append([_p(_case(l is not None), S_CENTRE), _p(t.libelle),
                     _p("D" if t.est_dangereux else "ND", S_CENTRE),
                     _p(l.conditionnement if l else t.conditionnement_defaut),
                     _p(l.nb_contenants if l and l.nb_contenants is not None else "", S_CENTRE),
                     _p(_fmt_kg(l.poids_kg) if l else "", S_CENTRE)])
        if t.est_dangereux:
            style_lignes.append(("BACKGROUND", (0, i), (-1, i), ROUGE_CLAIR))
    n = len(data)
    data.append(["", _p("TOTAL", S_GRAS), "", "", "", _p("" if vierge else _fmt_kg(bon.poids_total), S_CENTRE_GRAS)])
    style_lignes += [("SPAN", (1, n), (4, n)), ("BACKGROUND", (0, n), (-1, n), GRIS_TITRE)]
    hauteurs = None
    if vierge:  # lignes plus hautes pour écrire à la main, tant que la page A5 suffit
        h = 6 * mm if len(affiches) <= 8 else (5 * mm if len(affiches) <= 10 else None)
        hauteurs = [None] + [h] * (len(data) - 1)
    dechets = Table(data, colWidths=[UTILE * x for x in (0.07, 0.33, 0.07, 0.27, 0.1, 0.16)],
                    rowHeights=hauteurs)
    story += [_grille(dechets, style_lignes),
              _p("D = dangereux (lignes surlignées en rouge) · ND = non dangereux", ParagraphStyle(
                  "leg", parent=S_NORMAL, fontSize=5.5, textColor=colors.HexColor("#555555"))),
              Spacer(1, 1.5 * mm)]

    # --- 3. Observations
    story.append(_section("3. OBSERVATIONS"))
    if not vierge and bon.observations:
        story.append(_grille(Table([[_p(bon.observations)]], colWidths=[UTILE])))
    else:
        story.append(_vide(14 * mm if vierge and len(affiches) <= 8 else 8 * mm))
    story.append(Spacer(1, 2 * mm))

    # --- 4. Validation et signatures
    story.append(_section("4. VALIDATION ET SIGNATURES"))
    roles = [("DEMANDEUR", "Demandeur"), ("HSE", "Responsable HSE"), ("MAGASIN", "Magasin / logistique"),
             ("GARDE", "Agent de sécurité (poste de garde)"), ("CHAUFFEUR", "Prestataire / chauffeur")]
    ligne_titres, ligne_noms, ligne_dates, ligne_sigs = [], [], [], []
    for code, libelle in roles:
        s = None if vierge else bon.signature(code)
        ligne_titres.append(_p(libelle, S_CENTRE_GRAS))
        ligne_noms.append(_p(s.nom if s else "Nom :", S_CENTRE))
        ligne_dates.append(_p(s.date_heure.strftime("%d/%m/%Y %H:%M") if s else "Date / heure :", S_CENTRE))
        ligne_sigs.append(_image_signature(s.image_png) if s else "")
    sig = Table([ligne_titres, ligne_noms, ligne_dates, ligne_sigs], colWidths=[UTILE / 5] * 5,
                rowHeights=[None, None, None, 17 * mm])
    story.append(_grille(sig, [("BACKGROUND", (0, 0), (-1, 0), GRIS_TITRE), ("ALIGN", (0, 3), (-1, 3), "CENTER")]))

    page = _dessiner_page(bon)
    doc.build(story, onFirstPage=page, onLaterPages=page)
    return buf.getvalue()


def _vide(hauteur):
    t = Table([[""]], colWidths=[UTILE], rowHeights=[hauteur])
    return _grille(t)
