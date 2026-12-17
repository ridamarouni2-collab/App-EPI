"""Documents des prestataires : autorisation scannée, consultation depuis le bon et le poste de garde."""
import pytest

from app import config
from tests.test_pages import client, login  # noqa: F401
from tests.test_regles_blocage import amener_au_magasin, nouveau


@pytest.fixture(autouse=True)
def dossier_temp(tmp_path, monkeypatch):
    monkeypatch.setattr(config, "DOSSIER_PIECES", tmp_path)
    return tmp_path


def test_autorisation_du_prestataire(client, db, ref, dossier_temp):  # noqa: F811
    p = ref["p_ok"]
    login(client, "hse")
    r = client.post(f"/referentiels/prestataires/{p.id}/documents", follow_redirects=False,
                    data={"type_doc": "AUTORISATION"},
                    files={"fichier": ("AUTORISATION DE COLLECTE 2025.pdf", b"%PDF-1.4 scan", "application/pdf")})
    assert r.headers["location"].endswith("#documents")
    page = client.get(r.headers["location"]).text
    assert "1 document(s) ajouté(s)" in page and "AUTORISATION DE COLLECTE 2025.pdf" in page
    assert len(list(dossier_temp.rglob("*.pdf"))) == 1
    lien = page.split(f'href="/prestataires/{p.id}/documents/')[1].split('"')[0]

    # Visible depuis le bon et au poste de garde ; consultable par le garde
    bon = nouveau(db, ref)
    amener_au_magasin(db, bon, ref)
    assert "Voir l'autorisation" in client.get(f"/bons/{bon.id}").text
    client.get("/logout")
    login(client, "garde")
    assert "Voir l'autorisation" in client.get(f"/garde/{bon.id}").text
    r = client.get(f"/prestataires/{p.id}/documents/{lien}")
    assert r.status_code == 200 and r.content == b"%PDF-1.4 scan" and r.headers["content-disposition"].startswith("inline")
    # Le garde ne peut ni ajouter ni supprimer
    r = client.post(f"/referentiels/prestataires/{p.id}/documents", files={"fichier": ("x.pdf", b"x", "application/pdf")})
    assert "Accès refusé" in r.text
    assert "Accès refusé" in client.post(f"/referentiels/prestataires/{p.id}/documents/{lien}/supprimer").text

    # Le HSE supprime
    client.get("/logout")
    login(client, "hse")
    r = client.post(f"/referentiels/prestataires/{p.id}/documents/{lien}/supprimer", follow_redirects=False)
    assert "Document supprimé" in client.get(r.headers["location"]).text
    assert not list(dossier_temp.rglob("*.pdf"))


def test_document_refuse_et_mauvais_prestataire(client, ref, dossier_temp):  # noqa: F811
    login(client, "hse")
    r = client.post(f"/referentiels/prestataires/{ref['p_ok'].id}/documents", follow_redirects=False,
                    files={"fichier": ("script.exe", b"MZ", "application/octet-stream")})
    assert "non accepté" in client.get(r.headers["location"]).text
    client.post(f"/referentiels/prestataires/{ref['p_ok'].id}/documents", files={"fichier": ("a.pdf", b"%PDF", "application/pdf")})
    assert client.get(f"/prestataires/{ref['p_nd'].id}/documents/1").status_code == 404
