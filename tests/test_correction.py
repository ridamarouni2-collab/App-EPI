"""Correction d'un bon déjà sorti (HSE uniquement, avec motif, tracée dans l'historique)."""
from datetime import date

from app.services import workflow as wf
from app.services.bons import corriger_bon
from app.services.pdf_bon import generer_pdf_bon
from tests.test_pages import client, login  # noqa: F401
from tests.test_regles_blocage import amener_au_magasin, confirmer, formulaire, motifs_de, nouveau


def bon_cloture(db, ref, **kw):
    bon = nouveau(db, ref, **kw)
    amener_au_magasin(db, bon, ref)
    confirmer(db, bon, ref)
    wf.executer_action(db, bon, "cloturer", ref["HSE"])
    db.commit()
    return bon


def test_seul_hse_corrige_un_bon_sorti(db, ref):
    bon = bon_cloture(db, ref)
    assert wf.peut_corriger(bon, ref["HSE"])
    for r in ("DEMANDEUR", "MAGASIN", "GARDE", "LECTURE"):
        assert not wf.peut_corriger(bon, ref[r])
    brouillon = nouveau(db, ref)
    assert not wf.peut_corriger(brouillon, ref["HSE"])


def test_correction_tracee_sans_toucher_statut_ni_signatures(db, ref):
    bon = bon_cloture(db, ref)
    nb_sig = len(bon.signatures)
    ref["p_ok"].num_autorisation = "A-1-NOUVEAU"  # la fiche prestataire a changé depuis
    f = formulaire(ref, dechets=(("carton", 310.5),), immatriculation="999-b-1", motif_correction="Ticket de pesée reçu")
    changements = corriger_bon(db, bon, ref["HSE"], f)
    db.commit()
    assert bon.statut == "CLOTURE" and len(bon.signatures) == nb_sig
    assert bon.poids_total == 310.5 and bon.immatriculation == "999-B-1"
    assert bon.num_autorisation_collecteur == "A-1"  # gardé tel qu'au jour de la sortie
    assert "Carton – poids (kg) : 250 → 310,5" in changements
    h = bon.historique[-1]
    assert h.action == "Correction après sortie (HSE)" and "Ticket de pesée reçu" in h.commentaire
    assert generer_pdf_bon(bon, [ref["carton"]]).startswith(b"%PDF")


def test_correction_refusee_sans_motif_ou_poids_ou_autre_annee(db, ref):
    bon = bon_cloture(db, ref)
    assert "Le motif de la correction est obligatoire." in motifs_de(
        lambda: corriger_bon(db, bon, ref["HSE"], formulaire(ref)))
    db.rollback()
    assert any("Poids manquant" in m for m in motifs_de(
        lambda: corriger_bon(db, bon, ref["HSE"], formulaire(ref, dechets=(("carton", None),), motif_correction="x"))))
    db.rollback()
    autre = date(bon.annee - 1, 6, 1).isoformat()
    assert any("La date doit rester" in m for m in motifs_de(
        lambda: corriger_bon(db, bon, ref["HSE"], formulaire(ref, date_sortie=autre, motif_correction="x"))))
    db.rollback()
    db.refresh(bon)
    assert bon.poids_total == 250


def test_pages_correction(client, ref):  # noqa: F811
    login(client, "demandeur")
    r = client.post("/bons/nouveau", data=formulaire(ref), follow_redirects=False)
    bon_id = int(r.headers["location"].rsplit("/", 1)[1])
    client.get("/logout")
    login(client, "hse")
    # Bon encore en brouillon : pas de correction possible
    assert "Accès refusé" in client.get(f"/bons/{bon_id}/corriger").text


def test_pages_correction_bon_cloture(client, db, ref):  # noqa: F811
    bon = bon_cloture(db, ref)
    login(client, "hse")
    page = client.get(f"/bons/{bon.id}").text
    assert "Corriger (HSE)" in page
    assert "Motif de la correction" in client.get(f"/bons/{bon.id}/corriger").text
    # Sans motif : formulaire réaffiché avec l'erreur, rien n'est enregistré
    r = client.post(f"/bons/{bon.id}/corriger", data=formulaire(ref, dechets=(("carton", 400),)))
    assert "Correction non enregistrée" in r.text and "motif" in r.text
    db.expire_all()
    assert db.get(type(bon), bon.id).poids_total == 250
    # Avec motif
    r = client.post(f"/bons/{bon.id}/corriger", follow_redirects=False,
                    data=formulaire(ref, dechets=(("carton", 400),), motif_correction="Erreur de pesée"))
    page = client.get(r.headers["location"]).text
    assert "Bon corrigé (1 modification(s)" in page and "Carton – poids (kg) : 250 → 400" in page
    # Les autres rôles n'ont pas accès
    client.get("/logout")
    login(client, "magasin")
    assert "Corriger (HSE)" not in client.get(f"/bons/{bon.id}").text
    assert "Accès refusé" in client.post(f"/bons/{bon.id}/corriger", data=formulaire(ref, motif_correction="x")).text
