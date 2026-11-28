# Firebase setup

The app runs in **local demo mode** until Firebase configuration is supplied at build time. No Firebase identifiers or keys are committed to the repository.

## 1. Create the project
1. Create a Firebase project in the [Firebase console](https://console.firebase.google.com). Choose a region close to your sites; the functions use `europe-west1` (change it in `functions/src/index.ts` and `FIREBASE_FUNCTIONS_REGION` if needed).
2. Enable **Authentication → Email/Password**. Do not enable public sign-up in the UI: accounts are created by an administrator in the console (or by inviting users).
3. Create the **Cloud Firestore** database (production mode) and **Storage**.
4. Upgrade to the Blaze plan, which Cloud Functions requires.
5. Register an Android app (`com.undergroundscan.underground_scan_ai`) and an iOS app (`com.undergroundscan.undergroundScanAi`).

## 2. Configure the app
```bash
cp config/firebase.example.json config/firebase.json   # git-ignored
# fill in the values shown in Project settings → Your apps
flutter run --dart-define-from-file=config/firebase.json
```
Settings → *Data server* shows which backend the app is using.

## 3. Deploy rules, indexes and functions
```bash
npm i -g firebase-tools
firebase login
firebase use --add            # select your project (the repo default is the emulator-only demo project)
(cd functions && npm ci)
firebase deploy --only firestore:rules,firestore:indexes,storage,functions
```

## 4. Create the first administrator
Nobody can assign roles before an administrator exists, so run the bootstrap script once:
1. Create the account in **Authentication → Users**.
2. Download a service-account key (Project settings → Service accounts). Keep it **outside** the repository and never commit it.
3. Run:
```bash
cd functions
export GOOGLE_APPLICATION_CREDENTIALS=/secure/path/key.json
npm run build && npm run bootstrap-admin -- admin@your-company.com
```
4. Delete the key file when done. All later role changes are made in the app under *Settings → User management*.

## How access works
| Role | Can do |
|---|---|
| Administrator | Everything, including sites, user roles and enabling/disabling accounts, and deletions (always audited) |
| HSE | Risk zones, corrective actions, validating inspections and actions, confirming networks |
| Maintenance | Scan sessions, networks and segments (including confirming them as documented or verified) |
| Inspector | Scan sessions, photos and inspections. Can record pipe information **only as `suspected`** |

- A new account has **no role** and cannot enter the app until an administrator assigns one.
- After a role change the user's sessions are revoked, so the new role applies at their next sign-in.

## Local development with the emulators (no cloud project needed)
Requires Java 21 and Node 22.
```bash
(cd functions && npm ci && npm run build)
firebase emulators:start --project demo-underground-scan
# config/firebase.json: any non-empty dummy values + "FIREBASE_EMULATOR_HOST": "10.0.2.2" (Android emulator) or "localhost"
```
