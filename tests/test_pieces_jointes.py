"""Pièces jointes : ajout, téléchargement, droits, refus des fichiers non acceptés."""
import pytest

from app import config
from tests.test_pages import client, login  # noqa: F401  (fixture réutilisée)


@pytest.fixture(autouse=True)
def dossier_temp(tmp_path, monkeypatch):
    monkeypatch.setattr(config, "DOSSIER_PIECES", tmp_path / "pj")
    return tmp_path / "pj"


def _post(client, url, **kw):
    """POST puis affichage de la page (le cookie de session doit suivre la redirection)."""
    r = client.post(url, follow_redirects=False, **kw)
    return client.get(r.headers["location"]) if r.status_code == 303 else r


def _creer_bon(client, ref):
    login(client, "demandeur")
    r = client.post("/bons/nouveau", data={"date_sortie": "2026-12-07", "service_id": ref["service"].id,
                                           "demandeur_nom": "D", f"ligne_{ref['carton'].id}_coche": "1"},
                    follow_redirects=False)
    return int(r.headers["location"].rsplit("/", 1)[1])


def test_joindre_telecharger_supprimer(client, ref, dossier_temp):  # noqa: F811
    bon_id = _creer_bon(client, ref)
    contenu = b"%PDF-1.4 facture test"
    r = _post(client, f"/bons/{bon_id}/pieces", data={"type_doc": "FACTURE"},
                    files=[("fichier", ("Facture 12.pdf", contenu, "application/pdf")),
                           ("fichier", ("photo.jpg", b"\xff\xd8\xff jpeg", "image/jpeg"))])
    page = r.text
    assert "Facture 12.pdf" in page and "photo.jpg" in page and "2 pièce(s) jointe(s)" in page
    assert len(list(dossier_temp.rglob("*.*"))) == 2

    lien = page.split('href="/bons/%d/pieces/' % bon_id)[1].split('"')[0]
    r = client.get(f"/bons/{bon_id}/pieces/{lien}")
    assert r.status_code == 200 and r.content == contenu
    assert r.headers["content-disposition"].startswith("inline")

    # Lecture seule : voit et télécharge, mais ne peut ni joindre ni supprimer
    client.get("/logout")
    login(client, "lecture")
    assert client.get(f"/bons/{bon_id}/pieces/{lien}").status_code == 200
    r = _post(client, f"/bons/{bon_id}/pieces", files={"fichier": ("x.pdf", b"x", "application/pdf")})
    assert "Accès refusé" in r.text
    assert "Accès refusé" in client.post(f"/bons/{bon_id}/pieces/{lien}/supprimer").text

    # L'auteur peut supprimer sa pièce
    client.get("/logout")
    login(client, "demandeur")
    r = _post(client, f"/bons/{bon_id}/pieces/{lien}/supprimer")
    assert "Pièce jointe supprimée" in r.text and "Facture 12.pdf" not in r.text.split("Historique")[0]
    assert len(list(dossier_temp.rglob("*.*"))) == 1


def test_fichier_refuse(client, ref, dossier_temp):  # noqa: F811
    bon_id = _creer_bon(client, ref)
    r = _post(client, f"/bons/{bon_id}/pieces", data={"type_doc": "AUTRE"},
                    files={"fichier": ("virus.exe", b"MZ", "application/octet-stream")})
    assert "non accepté" in r.text
    assert not list(dossier_temp.rglob("*.*"))


def test_trop_lourd(client, ref, dossier_temp, monkeypatch):  # noqa: F811
    monkeypatch.setattr(config, "TAILLE_MAX_PIECE_MO", 1)
    bon_id = _creer_bon(client, ref)
    r = _post(client, f"/bons/{bon_id}/pieces", files={"fichier": ("gros.pdf", b"0" * (2 * 1024 * 1024), "application/pdf")})
    assert "trop lourd" in r.text
    assert not list(dossier_temp.rglob("*.*"))


def test_piece_d_un_autre_bon_introuvable(client, ref):  # noqa: F811
    bon_id = _creer_bon(client, ref)
    client.post(f"/bons/{bon_id}/pieces", files={"fichier": ("a.pdf", b"%PDF", "application/pdf")})
    autre = _creer_bon(client, ref)
    assert client.get(f"/bons/{autre}/pieces/1").status_code == 404
