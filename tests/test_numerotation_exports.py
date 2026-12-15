"""Numérotation, PDF A5, exports Excel, alertes et indicateurs."""
from datetime import date, timedelta
from io import BytesIO

from openpyxl import load_workbook

from app.models import BonSortie
from app.services.alertes import autorisations_a_surveiller, bons_bloques
from app.services.bons import creer_bon
from app.services.excel import export_registre
from app.services.indicateurs import calculer
from app.services.numerotation import attribuer_numero
from app.services.pdf_bon import generer_pdf_bon
from tests.test_regles_blocage import amener_au_magasin, confirmer, formulaire, nouveau


def test_format_numero_et_increment(db, ref):
    b1 = creer_bon(db, ref["DEMANDEUR"], formulaire(ref))
    db.flush()
    b2 = creer_bon(db, ref["DEMANDEUR"], formulaire(ref))
    db.flush()
    an = date.today().year
    assert b1.numero == f"BSD-0001/{an}"
    assert b2.numero == f"BSD-0002/{an}"


def test_numero_remis_a_zero_chaque_annee(db, ref):
    for annee in (2026, 2026, 2026):
        b = BonSortie(date_sortie=date(annee, 5, 1))
        attribuer_numero(db, b, annee)
        db.add(b)
        db.flush()
    b = BonSortie(date_sortie=date(2027, 1, 2))
    attribuer_numero(db, b, 2027)
    assert b.numero == "BSD-0001/2027"
    b2 = BonSortie(date_sortie=date(2026, 12, 31))
    attribuer_numero(db, b2, 2026)
    assert b2.numero == "BSD-0004/2026"


def test_pdf_a5_une_page(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300), ("carton", 1234.5)), bordereau="BS-1",
                  observations="Test d'observation")
    pdf = generer_pdf_bon(bon, [ref["carton"], ref["huile"]])
    assert pdf.startswith(b"%PDF")
    assert pdf.count(b"/Type /Page\n") + pdf.count(b"/Type /Page ") + pdf.count(b"/Type /Page>") >= 1
    assert b"/MediaBox [ 0 0 419.5276 595.2756 ]" in pdf  # A5 portrait (148 x 210 mm)


def test_export_registre(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300), ("carton", 100)), bordereau="BS-1")
    wb = load_workbook(BytesIO(export_registre([bon])))
    ws = wb.active
    assert ws.max_row == 3  # en-tête + 2 lignes
    assert ws["A2"].value == bon.numero
    assert {ws.cell(r, 15).value for r in (2, 3)} == {"Huile usagée", "Carton"}


def test_indicateurs_et_taux_valorisation(db, ref):
    b1 = nouveau(db, ref, dechets=(("carton", 300),))  # recyclage
    b2 = nouveau(db, ref, dechets=(("huile", 100),), bordereau="BS", destination_finale="ELIMINATION")
    for b in (b1, b2):
        amener_au_magasin(db, b, ref)
        confirmer(db, b, ref)
    db.commit()
    ind = calculer(db, date.today().year)
    assert ind["total_kg"] == 400
    assert ind["dangereux_kg"] == 100
    assert ind["taux_valorisation"] == 75.0
    assert ind["nb_sorties"] == 2


def test_alertes_autorisations(db, ref):
    ref["p_ok"].date_expiration_autorisation = date.today() + timedelta(days=10)
    db.commit()
    noms = {a["prestataire"].nom: a for a in autorisations_a_surveiller(db)}
    assert "Agréé DD" in noms and noms["Agréé DD"]["jours"] == 10 and not noms["Agréé DD"]["expire"]
    assert noms["Expiré"]["expire"]
    assert "Non agréé DD" not in noms  # expire dans 200 jours


def test_alerte_bon_valide_devenu_bloque(db, ref):
    ref["p_ok"].date_expiration_autorisation = date.today() + timedelta(days=1)
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="BS-1")
    amener_au_magasin(db, bon, ref)
    ref["p_ok"].date_expiration_autorisation = date.today() - timedelta(days=1)
    db.commit()
    assert [x["bon"].id for x in bons_bloques(db)] == [bon.id]


def test_poids_trois_decimales():
    from app.services.bons import _float
    from app.services.pdf_bon import _fmt_kg
    from app.web import templates
    kg = templates.env.filters["kg"]
    assert _float("1864,183") == 1864.183 and _float("1 987,05") == 1987.05 and _float("0,911") == 0.911
    assert kg(1864.183) == "1 864,183" and kg(831) == "831,0" and kg(0.911) == "0,911" and kg(1987.1) == "1 987,1"
    assert _fmt_kg(2225.055) == "2 225,055"
    saisie = templates.env.filters["saisie_kg"]
    assert saisie(1864.183) == "1864,183" and saisie(250.0) == "250" and saisie(0.5) == "0,5"
