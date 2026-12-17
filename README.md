# Gestion des sorties de déchets – Neuwerk Maroc (Tanger)

Application web du **Département HSE** qui remplace le « Bon de sortie des déchets » papier (A5) :
création du bon, circuit de validation avec signatures à l'écran, contrôle au poste de garde,
PDF A5, registre des déchets, tableau de bord et alertes.

---

## 1. Installation pas à pas (Windows)

> **Méthode la plus simple** : après avoir installé Python (étape 1) et décompressé le projet
> (étape 2), **double-cliquez sur `lancer.bat`** dans le dossier du projet. La première fois, il
> installe tout (quelques minutes), crée la base de démonstration et ouvre le navigateur.
> Les fois suivantes, il démarre directement. Gardez la fenêtre noire ouverte pendant l'utilisation.
>
> ⚠ Sur un PC d'entreprise protégé par **Device Guard**, `pip.exe` et `uvicorn.exe` peuvent être
> bloqués : utilisez toujours `python -m pip` et `python -m uvicorn` (c'est ce que fait `lancer.bat`).
>
> ⚠ Les commandes ci-dessous se tapent dans l'**Invite de commandes** (`cmd`), **pas** dans la
> fenêtre « Python » (celle qui affiche `>>>`). Si vous voyez `>>>`, tapez `exit()` et fermez-la.

> Il suffit de faire ces étapes **une seule fois**.

### Étape 1 – Installer Python
1. Allez sur <https://www.python.org/downloads/> et téléchargez **Python 3.11 ou plus récent**.
2. Lancez l'installateur. **Important : cochez la case « Add python.exe to PATH »** en bas de la
   première fenêtre, puis cliquez sur « Install Now ».
3. Pour vérifier, ouvrez l'**Invite de commandes** (touche Windows, tapez `cmd`, Entrée) et tapez :
   ```
   python --version
   ```
   Vous devez voir par exemple `Python 3.12.4`.

### Étape 2 – Récupérer le projet
- **Avec Git** : `git clone <adresse-du-dépôt>`
- **Sans Git** : sur GitHub, bouton vert « Code » → « Download ZIP », puis décompressez le dossier
  (par exemple dans `C:\App-EPI`).

### Étape 3 – Ouvrir une invite de commandes dans le dossier du projet
```
cd C:\App-EPI
```
(remplacez par le chemin réel du dossier)

### Étape 4 – Créer un « environnement virtuel »
C'est un dossier qui contient les bibliothèques du projet, séparé du reste de l'ordinateur.
```
python -m venv .venv
.venv\Scripts\activate
```
Après la 2ᵉ commande, `(.venv)` apparaît au début de la ligne : l'environnement est activé.

### Étape 5 – Installer les bibliothèques
```
python -m pip install -r requirements.txt
```

### Étape 6 – Créer la base de données avec les données de démonstration
```
python -m scripts.init_demo
```

### Étape 7 – Lancer l'application
```
python -m uvicorn app.main:app --reload
```
Ouvrez votre navigateur à l'adresse **<http://localhost:8000>**.

Pour arrêter l'application : `Ctrl + C` dans l'invite de commandes.

### Les fois suivantes
Il suffit de refaire :
```
cd C:\App-EPI
.venv\Scripts\activate
python -m uvicorn app.main:app --reload
```

### Sous Linux / macOS
Mêmes étapes, avec `python3` au lieu de `python` et `source .venv/bin/activate` pour activer
l'environnement.

---

## 2. Comptes de démonstration

| Identifiant | Mot de passe | Rôle |
|---|---|---|
| `hse` | `hse123` | HSE (administrateur) : valide, gère les référentiels, voit tout |
| `demandeur` | `demo123` | Demandeur (Production) : crée et modifie ses brouillons |
| `maintenance` | `demo123` | Demandeur (Maintenance) |
| `magasin` | `demo123` | Magasin : valide l'étape magasin |
| `garde` | `demo123` | Poste de garde : vue mobile, confirme la sortie |
| `lecture` | `demo123` | Lecture seule : consultation et exports |

Les données de démo contiennent des cas à tester :
- **12345-A-40** : bon prêt à sortir → voyant **vert** au poste de garde ;
- **67890-B-40** : huile usagée validée, mais l'autorisation du prestataire a expiré depuis →
  **sortie interdite** ;
- un brouillon de déchets dangereux sans poids ni n° de bordereau, bloqué depuis 3 jours ;
- un prestataire dont l'autorisation expire dans 20 jours (alerte).

**Avant la mise en service réelle**, repartez d'une base vide (référentiels + compte `hse` seulement) :
```
python -m scripts.init_demo --reset --vide
```
puis changez le mot de passe `hse` dans **Utilisateurs** et créez les comptes réels.
(`--reset` efface **toutes** les données.)

---

## 3. Utiliser l'application depuis un téléphone (poste de garde)

1. Lancez l'application en l'ouvrant au réseau :
   ```
   python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
   ```
2. Trouvez l'adresse IP du PC : dans l'invite de commandes, tapez `ipconfig` et notez
   « Adresse IPv4 » (par exemple `192.168.1.25`).
3. Sur le téléphone connecté au **même Wi-Fi interne**, ouvrez `http://192.168.1.25:8000`.
4. Si la page ne s'ouvre pas, autorisez Python dans le **pare-feu Windows** (Windows le demande
   en général au premier lancement : cochez « Réseaux privés »).

Astuce : sur le téléphone, ajoutez la page à l'écran d'accueil (menu du navigateur →
« Ajouter à l'écran d'accueil ») pour l'ouvrir comme une application.

---

## 4. Personnalisation

| Quoi | Où |
|---|---|
| **Logo neuwerk** (web + PDF) | remplacez `app/static/img/logo_neuwerk.png` par le vrai logo (PNG, fond transparent de préférence), même nom de fichier |
| Clé de sécurité des sessions | créée automatiquement dans `data/.secret_key` (unique par installation) ; ou variable d'environnement `SECRET_KEY` |
| Base de données | variable d'environnement `DATABASE_URL` (voir § 7) |
| Délai d'alerte autorisation (30 j), bon bloqué (48 h) | `app/config.py` |
| Destinations comptées dans le taux de valorisation | `DESTINATIONS_VALORISEES` dans `app/config.py` (Vente-reprise non comptée par défaut) |
| Pied de page du PDF | `PIED_DE_PAGE` dans `app/config.py` |

Les types de déchets, prestataires, services et utilisateurs se gèrent **depuis l'application**
(menus réservés au HSE). Rien n'est supprimé : on décoche « Actif » pour garder l'historique.

---

## 5. Règles métier appliquées

**Circuit** : Brouillon → Validé HSE → Validé magasin → Sortie confirmée (poste de garde) → Clôturé
(+ « Refuser » = retour en brouillon avec motif, + « Annuler » réservé au HSE).

| Étape | Qui | Blocages |
|---|---|---|
| Validation HSE | HSE | au moins un déchet ; **poids > 0 sur chaque ligne cochée** ; service, demandeur, prestataire, immatriculation, chauffeur et destination remplis ; signature du demandeur ; signature HSE ; règles « déchets dangereux » |
| Validation magasin | Magasin (ou HSE) | statut « Validé HSE » ; signature magasin |
| Confirmation de sortie | Garde (ou HSE) | **jamais sans validation HSE** (ni sans validation magasin) ; règles « déchets dangereux » **vérifiées une 2ᵉ fois** ; signatures garde + chauffeur ; l'heure de sortie est enregistrée automatiquement |
| Clôture | HSE | sortie confirmée |

**Règles « déchets dangereux »** (si le bon contient au moins un déchet dangereux) : blocage si
le prestataire n'est **pas autorisé** pour les déchets dangereux, si son **autorisation est
expirée** (ou sans date), ou si le **n° de bordereau de suivi** n'est pas saisi.

**Véhicules autorisés (déchets dangereux uniquement)** : sur la fiche d'un prestataire, saisir
les véhicules de son autorisation, un par ligne (« 96085-أ-59 ; Camion-citerne MAN »). Pour un bon
contenant un déchet dangereux, l'immatriculation est contrôlée automatiquement : **vert** si le
véhicule figure sur l'autorisation, **rouge** sinon, et le bon est alors **bloqué** (validation HSE et
poste de garde), de même si aucun véhicule n'est saisi pour ce prestataire. Pour les autres
déchets, tout véhicule est accepté. Les écritures « 96085-أ-59 », « 96085-A-59 », « 96085 A 59 »
ou « 96085A59 » sont reconnues comme la même plaque (le PDF l'écrit en lettres latines).

**Autorisation et documents du prestataire** : sur la fiche d'un prestataire (bouton « Modifier »),
la rubrique « Autorisation et documents » permet au HSE de joindre l'autorisation scannée (et un
contrat, une attestation d'assurance…). La dernière autorisation jointe est accessible par le lien
« 📄 Voir l'autorisation » dans la liste des prestataires, sur chaque bon et au poste de garde.
Fichiers rangés dans `data/pieces_jointes/prestataires/`.

**Certificat d'élimination** : sur un bon sorti, la rubrique « Certificat d'élimination » montre
s'il a été reçu (✅) ou s'il est attendu (⏳, pour les déchets dangereux ou la destination
Élimination), avec un bouton pour l'ajouter. Les alertes listent les certificats toujours absents
30 jours après la sortie.

Chaque action est enregistrée dans l'**historique** du bon (qui, quoi, quand, commentaire).
Le n° d'autorisation du collecteur est recopié dans le bon : un ancien bon reste juste même si la
fiche du prestataire change.

**Alertes** : autorisation d'un prestataire qui expire dans moins de 30 jours (ou expirée) ;
bon resté plus de 48 h au même statut (de Brouillon à Validé magasin) ; bon déjà validé qu'une
règle bloque désormais (par exemple autorisation expirée entre-temps).

**Correction après sortie** : sur un bon « Sortie confirmée » ou « Clôturé », le HSE dispose du
bouton « ✏ Corriger (HSE) » (erreur de pesée, de plaque…). Le motif est obligatoire ; le statut et
les signatures ne changent pas ; les mêmes contrôles restent appliqués (poids, champs obligatoires,
déchets dangereux à la date du bon) et la date doit rester dans l'année du numéro. L'historique
garde chaque changement « ancienne → nouvelle valeur », et le PDF indique « Bon corrigé après
sortie le … ».

**Pièces jointes** : sur la fiche d'un bon, la rubrique « Pièces jointes » permet de joindre un ou
plusieurs documents (BSD / bordereau de suivi, facture, ticket de pesée, certificat
d'élimination, photo, autre) : PDF, images, Excel, Word, CSV, TXT, e-mails Outlook, 15 Mo maximum
par fichier. Tous les rôles qui voient le bon peuvent joindre, sauf « Lecture » (même après
clôture, pour la facture). Le HSE peut supprimer toute pièce ; les autres seulement les leurs, tant
que le bon n'est pas clôturé. Ajouts et suppressions apparaissent dans l'historique. Les fichiers
sont rangés dans `data/pieces_jointes/<année>/<n° interne du bon>/`.

**Bon vierge** : le bouton « Imprimer un bon vierge » (page Bons de sortie) produit un bon A5 vide,
avec tous les types de déchets actifs, à remplir à la main (panne, coupure…).

**Numérotation** : `BSD-0001/2026`, remise à zéro chaque année (selon la date du bon). Une
contrainte en base empêche tout doublon.

---

## 6. Tests automatiques

```
python -m pytest
```
Les tests vérifient en particulier toutes les règles de blocage (poids, signatures, prestataire non
agréé, autorisation expirée, bordereau manquant, poste de garde sans validation HSE, nouvelle
vérification au poste de garde), les droits par rôle, la numérotation, le PDF A5, les exports Excel,
les indicateurs, les alertes, les pièces jointes, les véhicules autorisés et les certificats.

---

## 7. Sauvegarde et passage à PostgreSQL

- **Sauvegarde (SQLite)** : toutes les données sont dans le dossier `data` : la base `dechets.db`
  et les pièces jointes `pieces_jointes`. Copiez **tout le dossier `data`** régulièrement
  (application arrêtée, de préférence) sur un serveur ou un disque de sauvegarde.
- **Mise à jour de l'application** : remplacez seulement le dossier `app` par celui de la nouvelle
  version ; ne touchez pas à `data` ni à `.venv`. Les nouvelles tables sont créées au démarrage.
- **PostgreSQL** :
  ```
  pip install "psycopg[binary]"
  set DATABASE_URL=postgresql+psycopg://utilisateur:motdepasse@serveur:5432/dechets
  python -m scripts.init_demo --vide
  uvicorn app.main:app --host 0.0.0.0
  ```
  (sous Linux : `export DATABASE_URL=...`). Les tables sont créées automatiquement au premier
  démarrage. Pour faire évoluer la structure de la base plus tard sans perdre de données, il est
  conseillé d'ajouter l'outil de migration **Alembic**.

---

## 8. Organisation du code

```
app/
  main.py              démarrage de l'application FastAPI
  config.py            paramètres
  models.py            tables de la base (SQLAlchemy)
  services/
    workflow.py        circuit de validation et RÈGLES DE BLOCAGE (un seul endroit)
    bons.py            enregistrement du formulaire, filtres
    numerotation.py    BSD-0001/2026
    pdf_bon.py         PDF A5 (ReportLab)
    excel.py           exports .xlsx (openpyxl)
    indicateurs.py     tableau de bord
    alertes.py         alertes
  routers/             pages : bons, poste de garde, registre/tableau de bord, référentiels, connexion
  templates/           pages HTML (Jinja2)
  static/              CSS, JavaScript (signature, graphiques Chart.js), logo
scripts/init_demo.py   création de la base et données de démonstration
tests/                 tests automatiques (pytest)
```

Documentation technique de l'API (générée automatiquement) : <http://localhost:8000/api/docs>

---

© 2026 Neuwerk Maroc – Tanger · Conçu par MAROUNI Rida – HSE Département
