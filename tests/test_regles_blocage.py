"""Tests des règles de blocage et du circuit de validation."""
from datetime import date, timedelta

import pytest

from app.models import BonSortie
from app.services import workflow as wf
from app.services.bons import creer_bon
from tests.conftest import sig


def formulaire(ref, prestataire="p_ok", dechets=(("carton", 250),), bordereau="", **extra):
    f = {"date_sortie": date.today().isoformat(), "service_id": str(ref["service"].id),
         "demandeur_nom": "Youssef", "demandeur_matricule": "P1", "prestataire_id": str(ref[prestataire].id),
         "immatriculation": "12345-a-40", "nom_chauffeur": "Rachid", "destination_finale": "RECYCLAGE",
         "num_bordereau_suivi": bordereau}
    for cle, poids in dechets:
        tid = ref[cle].id
        f[f"ligne_{tid}_coche"] = "1"
        f[f"ligne_{tid}_poids"] = "" if poids is None else str(poids)
        f[f"ligne_{tid}_nb"] = "2"
    f.update(extra)
    return f


def nouveau(db, ref, signe=True, **kw) -> BonSortie:
    bon = creer_bon(db, ref["DEMANDEUR"], formulaire(ref, **kw))
    db.flush()
    if signe:
        wf.signer_demandeur(db, bon, ref["DEMANDEUR"], sig("DEMANDEUR", "Youssef"))
    db.commit()
    return bon


def valider_hse(db, bon, ref, jour=None):
    wf.executer_action(db, bon, "valider_hse", ref["HSE"], signatures=[sig("HSE")], jour=jour)


def amener_au_magasin(db, bon, ref):
    valider_hse(db, bon, ref)
    wf.executer_action(db, bon, "valider_magasin", ref["MAGASIN"], signatures=[sig("MAGASIN")])
    db.commit()


def confirmer(db, bon, ref, jour=None):
    wf.executer_action(db, bon, "confirmer_sortie", ref["GARDE"],
                       signatures=[sig("GARDE"), sig("CHAUFFEUR", "Rachid")], jour=jour)


def motifs_de(fn) -> list[str]:
    with pytest.raises(wf.BlocageError) as e:
        fn()
    return e.value.motifs


# --- Poids obligatoire ------------------------------------------------------------

def test_poids_obligatoire_avant_validation_hse(db, ref):
    bon = nouveau(db, ref, dechets=(("carton", None),))
    motifs = motifs_de(lambda: valider_hse(db, bon, ref))
    assert any("Poids manquant" in m and "Carton" in m for m in motifs)
    assert bon.statut == wf.BROUILLON


def test_poids_zero_refuse(db, ref):
    bon = nouveau(db, ref, dechets=(("carton", 0),))
    assert any("Poids manquant" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_bon_sans_dechet_refuse(db, ref):
    bon = nouveau(db, ref, dechets=())
    assert any("Aucun déchet" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_signature_demandeur_obligatoire(db, ref):
    bon = nouveau(db, ref, signe=False)
    assert any("signature du demandeur" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_signature_hse_obligatoire(db, ref):
    bon = nouveau(db, ref)
    motifs = motifs_de(lambda: wf.executer_action(db, bon, "valider_hse", ref["HSE"], signatures=[]))
    assert any("Responsable HSE" in m for m in motifs)


def test_validation_hse_ok_non_dangereux(db, ref):
    bon = nouveau(db, ref)
    valider_hse(db, bon, ref)
    assert bon.statut == wf.VALIDE_HSE
    assert bon.signature("HSE") is not None


# --- Déchets dangereux --------------------------------------------------------------

def test_dangereux_prestataire_non_autorise(db, ref):
    bon = nouveau(db, ref, prestataire="p_nd", dechets=(("huile", 300),), bordereau="BS-1")
    motifs = motifs_de(lambda: valider_hse(db, bon, ref))
    assert any("n'est pas autorisé pour les déchets dangereux" in m for m in motifs)


def test_dangereux_autorisation_expiree(db, ref):
    bon = nouveau(db, ref, prestataire="p_exp", dechets=(("huile", 300),), bordereau="BS-1")
    motifs = motifs_de(lambda: valider_hse(db, bon, ref))
    assert any("a expiré" in m for m in motifs)


def test_dangereux_autorisation_sans_date(db, ref):
    ref["p_ok"].date_expiration_autorisation = None
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="BS-1")
    assert any("pas de date de validité" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_dangereux_sans_bordereau(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="")
    motifs = motifs_de(lambda: valider_hse(db, bon, ref))
    assert any("bordereau de suivi" in m for m in motifs)


def test_dangereux_bordereau_espaces_seulement(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="   ")
    assert any("bordereau" in m for m in motifs_de(lambda: valider_hse(db, bon, ref)))


def test_dangereux_tous_les_motifs_cumules(db, ref):
    bon = nouveau(db, ref, prestataire="p_nd", dechets=(("huile", None),), bordereau="")
    ref["p_nd"].date_expiration_autorisation = date.today() - timedelta(days=3)
    motifs = motifs_de(lambda: valider_hse(db, bon, ref))
    assert len([m for m in motifs if m.startswith("Déchet dangereux")]) == 3
    assert any("Poids manquant" in m for m in motifs)


def test_dangereux_conforme_passe(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300), ("carton", 100)), bordereau="BS-1")
    valider_hse(db, bon, ref)
    assert bon.statut == wf.VALIDE_HSE


def test_autorisation_expirant_aujourdhui_est_valable(db, ref):
    ref["p_ok"].date_expiration_autorisation = date.today()
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="BS-1")
    valider_hse(db, bon, ref)
    assert bon.statut == wf.VALIDE_HSE


def test_non_dangereux_prestataire_non_agree_dd_passe(db, ref):
    """Les règles « dangereux » ne s'appliquent pas à un bon sans déchet dangereux."""
    bon = nouveau(db, ref, prestataire="p_nd", dechets=(("carton", 100),))
    valider_hse(db, bon, ref)
    assert bon.statut == wf.VALIDE_HSE


# --- Poste de garde ----------------------------------------------------------------------

def test_garde_ne_peut_pas_confirmer_sans_validation_hse(db, ref):
    bon = nouveau(db, ref)
    motifs = motifs_de(lambda: confirmer(db, bon, ref))
    assert any("pas été validé par le HSE" in m for m in motifs)
    assert bon.statut == wf.BROUILLON


def test_garde_ne_peut_pas_confirmer_sans_validation_magasin(db, ref):
    bon = nouveau(db, ref)
    valider_hse(db, bon, ref)
    assert any("magasin" in m for m in motifs_de(lambda: confirmer(db, bon, ref)))


def test_garde_reverifie_autorisation_expiree_apres_validation(db, ref):
    """L'autorisation expire entre la validation HSE et le passage au poste de garde."""
    ref["p_ok"].date_expiration_autorisation = date.today() + timedelta(days=2)
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="BS-1")
    amener_au_magasin(db, bon, ref)
    assert bon.statut == wf.VALIDE_MAGASIN
    dans_5_jours = date.today() + timedelta(days=5)
    motifs = motifs_de(lambda: confirmer(db, bon, ref, jour=dans_5_jours))
    assert any("a expiré" in m for m in motifs)


def test_garde_signatures_obligatoires(db, ref):
    bon = nouveau(db, ref)
    amener_au_magasin(db, bon, ref)
    motifs = motifs_de(lambda: wf.executer_action(db, bon, "confirmer_sortie", ref["GARDE"],
                                                  signatures=[sig("GARDE")]))
    assert any("chauffeur" in m for m in motifs)


def test_circuit_complet_et_historique(db, ref):
    bon = nouveau(db, ref, dechets=(("huile", 300),), bordereau="BS-1")
    amener_au_magasin(db, bon, ref)
    confirmer(db, bon, ref)
    assert bon.statut == wf.SORTIE_CONFIRMEE
    assert bon.heure_sortie is not None
    wf.executer_action(db, bon, "cloturer", ref["HSE"])
    db.commit()
    assert bon.statut == wf.CLOTURE
    transitions = [(h.ancien_statut, h.nouveau_statut) for h in bon.historique if h.nouveau_statut]
    assert transitions == [("", "BROUILLON"), ("BROUILLON", "VALIDE_HSE"), ("VALIDE_HSE", "VALIDE_MAGASIN"),
                           ("VALIDE_MAGASIN", "SORTIE_CONFIRMEE"), ("SORTIE_CONFIRMEE", "CLOTURE")]
    assert all(h.utilisateur_nom and h.date_heure for h in bon.historique)
    assert {s.role_signataire for s in bon.signatures} == {"DEMANDEUR", "HSE", "MAGASIN", "GARDE", "CHAUFFEUR"}


# --- Rôles, refus, annulation ----------------------------------------------------------------

@pytest.mark.parametrize("role", ["DEMANDEUR", "MAGASIN", "GARDE", "LECTURE"])
def test_seul_hse_valide_etape_hse(db, ref, role):
    bon = nouveau(db, ref)
    motifs = motifs_de(lambda: wf.executer_action(db, bon, "valider_hse", ref[role], signatures=[sig("HSE")]))
    assert any("ne permet pas" in m for m in motifs)


def test_lecture_ne_peut_rien_faire(db, ref):
    bon = nouveau(db, ref)
    assert wf.actions_disponibles(bon, ref["LECTURE"]) == []
    assert not wf.peut_modifier(bon, ref["LECTURE"])


def test_demandeur_modifie_seulement_ses_brouillons(db, ref):
    bon = nouveau(db, ref)
    assert wf.peut_modifier(bon, ref["DEMANDEUR"])
    autre = ref["DEMANDEUR"].__class__(nom="Autre", identifiant="autre", role="DEMANDEUR", mot_de_passe_hash="x")
    db.add(autre)
    db.flush()
    assert not wf.peut_modifier(bon, autre)
    assert not wf.peut_voir(bon, autre)
    valider_hse(db, bon, ref)
    assert not wf.peut_modifier(bon, ref["DEMANDEUR"])


def test_refus_exige_motif_et_revient_en_brouillon(db, ref):
    bon = nouveau(db, ref)
    valider_hse(db, bon, ref)
    assert any("motif" in m for m in motifs_de(lambda: wf.executer_action(db, bon, "refuser", ref["MAGASIN"])))
    wf.executer_action(db, bon, "refuser", ref["MAGASIN"], commentaire="Poids incohérent")
    assert bon.statut == wf.BROUILLON
    assert bon.signature("HSE") is None and bon.signature("DEMANDEUR") is not None
    assert bon.historique[-1].commentaire == "Poids incohérent"


def test_annulation_reservee_hse(db, ref):
    bon = nouveau(db, ref)
    motifs_de(lambda: wf.executer_action(db, bon, "annuler", ref["DEMANDEUR"], commentaire="x"))
    wf.executer_action(db, bon, "annuler", ref["HSE"], commentaire="Doublon")
    assert bon.statut == wf.ANNULE


def test_bon_bloque_plus_de_48h(db, ref):
    from app.models import maintenant
    bon = nouveau(db, ref)
    assert not wf.est_bloque_depuis_trop_longtemps(bon)
    bon.statut_depuis = maintenant() - timedelta(hours=49)
    assert wf.est_bloque_depuis_trop_longtemps(bon)
    bon.statut = wf.CLOTURE
    assert not wf.est_bloque_depuis_trop_longtemps(bon)
