"""Véhicules autorisés (vert / rouge, blocage déchets dangereux) et certificat d'élimination."""
from datetime import date, timedelta

import pytest

from app import config
from app.models import VehiculeAutorise
from app.services import alertes as al
from app.services import vehicules
from app.services import workflow as wf
from tests.test_pages import client, login  # noqa: F401
from tests.test_regles_blocage import amener_au_magasin, confirmer, motifs_de, nouveau, valider_hse


@pytest.mark.parametrize("saisie", ["96085-أ-59", "96085 A 59", "96085a59", "59-أ-96085", "96085 - أ - 59", "٩٦٠٨٥-أ-٥٩"])
def test_normalisation_plaque(saisie):
    assert vehicules.normaliser(saisie) == "96085A59"


def test_lire_liste():
    assert vehicules.lire_liste("96085-أ-59 ; Camion-citerne MAN\n\n96009-أ-59\n96085 A 59 ; doublon") == [
        ("96085-أ-59", "Camion-citerne MAN"), ("96009-أ-59", "")]


@pytest.fixture
def flotte(db, ref):
    ref["p_ok"].vehicules = [VehiculeAutorise(immatriculation="96085-أ-59", description="Camion-citerne MAN")]
    db.commit()


def test_non_dangereux_tout_vehicule_accepte(db, ref, flotte):
    bon = nouveau(db, ref, immatriculation="11111-A-1")
    assert vehicules.verifier(bon) is None
    assert not any("véhicule" in m.lower() for m in wf.avertissements(bon))
    valider_hse(db, bon, ref)
    assert bon.statut == "VALIDE_HSE"


def test_dangereux_vert_rouge(db, ref, flotte):
    ok = nouveau(db, ref, dechets=(("huile", 80),), bordereau="B", immatriculation="96085-A-59")
    assert vehicules.verifier(ok).etat == "ok"
    nok = nouveau(db, ref, dechets=(("huile", 80),), bordereau="B", immatriculation="11111-A-1")
    assert vehicules.verifier(nok).etat == "nok"


def test_dangereux_sans_liste_de_vehicules_bloque(db, ref):
    ref["p_ok"].vehicules = []
    bon = nouveau(db, ref, dechets=(("huile", 80),), bordereau="B", immatriculation="96085-A-59")
    assert vehicules.verifier(bon).etat == "inconnu"
    assert any("Aucun véhicule autorisé" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_dangereux_vehicule_non_autorise_bloque(db, ref, flotte):
    bon = nouveau(db, ref, dechets=(("huile", 80),), bordereau="BSD-9", immatriculation="11111-A-1")
    assert any("ne figure pas sur l'autorisation" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))
    db.rollback()
    bon = nouveau(db, ref, dechets=(("huile", 80),), bordereau="BSD-9", immatriculation="96085 أ 59")
    amener_au_magasin(db, bon, ref)
    # Au poste de garde, la plaque est re-contrôlée (ex. véhicule retiré de la liste entre-temps)
    ref["p_ok"].vehicules = [VehiculeAutorise(immatriculation="96009-أ-59")]
    db.commit()
    assert any("ne figure pas" in m for m in motifs_de(lambda: confirmer(db, bon, ref)))


def test_pages_vehicules(client, db, ref):  # noqa: F811
    login(client, "hse")
    p = ref["p_ok"]
    r = client.post("/referentiels/prestataires", follow_redirects=False, data={
        "id": p.id, "nom": p.nom, "num_autorisation": "32/2024", "autorise_dangereux": "1", "actif": "1",
        "date_expiration_autorisation": (date.today() + timedelta(days=900)).isoformat(),
        "vehicules": "96085-أ-59 ; Camion-citerne MAN\n96009-أ-59 ; Fourgon Renault"})
    assert r.status_code == 303
    page = client.get("/referentiels/prestataires").text
    assert "96085-أ-59" in page and "96009-أ-59" in page
    db.expire_all()
    bon = nouveau(db, ref, dechets=(("huile", 80),), bordereau="B", immatriculation="96009-A-59")
    assert "Véhicule autorisé (DD)" in client.get(f"/bons/{bon.id}").text
    normal = nouveau(db, ref, immatriculation="11111-A-1")
    assert "Véhicule" not in client.get(f"/bons/{normal.id}").text.split("Détail des déchets")[0].split("Immatriculation")[1]
    assert "96009-أ-59" in client.get("/referentiels/prestataires?id=%d" % p.id).text
    # Recherche au poste de garde avec une autre écriture de la plaque
    amener_au_magasin(db, bon, ref)
    page = client.get("/garde?q=96009A59").text
    assert bon.numero in page and "✅ autorisé" in page


def test_certificat_elimination(client, db, ref, tmp_path, monkeypatch):  # noqa: F811
    monkeypatch.setattr(config, "DOSSIER_PIECES", tmp_path)
    vieux = date.today() - timedelta(days=40)
    bon = nouveau(db, ref, dechets=(("huile", 80),), bordereau="BSD-1", date_sortie=vieux.isoformat())
    amener_au_magasin(db, bon, ref)
    confirmer(db, bon, ref)
    db.commit()
    assert [x["bon"].id for x in al.certificats_manquants(db)] == [bon.id]

    login(client, "hse")
    page = client.get(f"/bons/{bon.id}").text
    assert "En attente" in page and "Ajouter le certificat d&#39;élimination" in page
    r = client.post(f"/bons/{bon.id}/pieces", follow_redirects=False, data={"type_doc": "CERTIFICAT"},
                    files={"fichier": ("Certificat élimination n°7.pdf", b"%PDF-1.4", "application/pdf")})
    assert r.headers["location"].endswith("#certificat")
    page = client.get(r.headers["location"]).text
    assert "Certificat d&#39;élimination ajouté" in page and "✅" in page and "Certificat élimination n°7.pdf" in page
    db.expire_all()
    assert al.certificats_manquants(db) == []


def test_pas_de_certificat_attendu_pour_recyclage_non_dangereux(db, ref):
    bon = nouveau(db, ref, date_sortie=(date.today() - timedelta(days=60)).isoformat())
    amener_au_magasin(db, bon, ref)
    confirmer(db, bon, ref)
    db.commit()
    assert al.certificats_manquants(db) == []
