"""Tests des pages web (connexion, droits, création d'un bon, PDF, Excel)."""
import pytest
from fastapi.testclient import TestClient
from sqlalchemy.orm import sessionmaker

from app.database import get_db
from app.main import creer_app
from tests.conftest import SIG_PNG


@pytest.fixture
def client(engine, ref):
    app = creer_app(initialiser_base=False)
    Session = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)

    def _db():
        s = Session()
        try:
            yield s
        finally:
            s.close()
    app.dependency_overrides[get_db] = _db
    return TestClient(app)


def login(client, identifiant):
    r = client.post("/login", data={"identifiant": identifiant, "mot_de_passe": "pw"}, follow_redirects=False)
    assert r.status_code == 303 and "login" not in r.headers["location"]


def test_redirection_si_non_connecte(client):
    r = client.get("/bons", follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"].startswith("/login")


def test_mauvais_mot_de_passe(client):
    r = client.post("/login", data={"identifiant": "hse", "mot_de_passe": "faux"}, follow_redirects=False)
    assert "/login" in r.headers["location"]


def test_parcours_complet_via_pages(client, ref):
    login(client, "demandeur")
    form = {"date_sortie": "2026-12-07", "service_id": ref["service"].id, "demandeur_nom": "User DEMANDEUR",
            "prestataire_id": ref["p_ok"].id, "immatriculation": "1-a-2", "nom_chauffeur": "Rachid",
            "destination_finale": "RECYCLAGE", f"ligne_{ref['carton'].id}_coche": "1",
            f"ligne_{ref['carton'].id}_poids": "120,5"}
    r = client.post("/bons/nouveau", data=form, follow_redirects=False)
    url = r.headers["location"]
    bon_id = int(url.rsplit("/", 1)[1])
    page = client.get(url).text
    assert "BSD-0001/2026" in page and "120,5" in page
    client.post(f"/bons/{bon_id}/signer", data={"sig_DEMANDEUR_nom": "User DEMANDEUR", "sig_DEMANDEUR_png": SIG_PNG})

    # Le magasin ne peut pas valider l'étape HSE
    client.get("/logout")
    login(client, "magasin")
    client.post(f"/bons/{bon_id}/action/valider_hse", data={"sig_HSE_nom": "x", "sig_HSE_png": SIG_PNG})
    assert "Brouillon" in client.get(f"/bons/{bon_id}").text

    client.get("/logout")
    login(client, "hse")
    client.post(f"/bons/{bon_id}/action/valider_hse", data={"sig_HSE_nom": "HSE", "sig_HSE_png": SIG_PNG})
    client.get("/logout")
    login(client, "magasin")
    client.post(f"/bons/{bon_id}/action/valider_magasin", data={"sig_MAGASIN_nom": "Mag", "sig_MAGASIN_png": SIG_PNG})
    client.get("/logout")
    login(client, "garde")
    assert "1-A-2" in client.get("/garde?q=1-A").text
    client.post(f"/bons/{bon_id}/action/confirmer_sortie",
                data={"sig_GARDE_nom": "G", "sig_GARDE_png": SIG_PNG, "sig_CHAUFFEUR_nom": "Rachid",
                      "sig_CHAUFFEUR_png": SIG_PNG, "retour": f"/garde/{bon_id}"})
    assert "SORTIE DÉJÀ CONFIRMÉE" in client.get(f"/garde/{bon_id}").text

    r = client.get(f"/bons/{bon_id}/pdf")
    assert r.status_code == 200 and r.headers["content-type"] == "application/pdf"

    client.get("/logout")
    login(client, "lecture")
    r = client.get("/registre/export.xlsx")
    assert r.status_code == 200 and r.content[:2] == b"PK"
    assert "Carton" in client.get("/registre").text
    assert client.get("/tableau-de-bord").status_code == 200


def test_lecture_ne_voit_pas_les_referentiels(client):
    login(client, "lecture")
    assert "Accès refusé" in client.get("/referentiels/prestataires").text


def test_pages_hse_accessibles(client):
    login(client, "hse")
    for url in ("/tableau-de-bord", "/bons", "/bons/nouveau", "/registre", "/alertes", "/garde",
                "/referentiels/dechets", "/referentiels/prestataires", "/referentiels/services", "/utilisateurs"):
        assert client.get(url).status_code == 200, url


def test_bon_vierge_pdf(client):
    login(client, "garde")
    r = client.get("/bons/vierge.pdf")
    assert r.status_code == 200 and r.headers["content-type"] == "application/pdf"
    assert b"/MediaBox [ 0 0 419.5276 595.2756 ]" in r.content
