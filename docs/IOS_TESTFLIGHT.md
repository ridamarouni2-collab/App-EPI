# Installing the app on an iPhone (TestFlight via Codemagic)

iOS apps can only be built on a Mac. Without one, **Codemagic** builds the app on a cloud Mac and uploads it to **TestFlight**, Apple's test app. The configuration is in `codemagic.yaml`.

## What you need
- An **Apple Developer Program** membership (99 USD / year): developer.apple.com/programs. Enrolment can take 1–2 days.
- A **Codemagic** account (codemagic.io; the free plan includes build minutes on macOS) connected to GitHub.
- The **TestFlight** app on the iPhone (App Store, free).

## 1. App Store Connect (once)
1. appstoreconnect.apple.com → **Apps → + → New App**:
   - platform iOS, name *Underground Scan AI*, language French;
   - bundle ID: register `com.undergroundscan.undergroundScanAi` first in developer.apple.com → Certificates, IDs & Profiles → Identifiers if it is not offered;
   - SKU: anything, e.g. `underground-scan-ai`.
2. In the new app → **App Information**, copy the numeric **Apple ID** (e.g. `6751234567`).
3. **Users and Access → Integrations → App Store Connect API → +**: name *Codemagic*, access **App Manager**. Download the `.p8` key (it can be downloaded only once) and note the **Issuer ID** and **Key ID**.

## 2. Codemagic (once)
1. codemagic.io → **Add application** → GitHub → `App-EPI` → Flutter App → use `codemagic.yaml`.
2. **Team settings → Integrations → Developer Portal → Connect**: name it exactly **`Underground Scan ASC`**, paste the Issuer ID and Key ID, upload the `.p8`.
3. **Team settings → Code signing identities → iOS certificates → Generate certificate** (type *Apple Distribution*, using the API key above). Then **iOS provisioning profiles → Fetch profiles** for `com.undergroundscan.undergroundScanAi` (type *App Store*), or create one there.
4. In `codemagic.yaml`, replace `APP_STORE_APPLE_ID: "0000000000"` with the Apple ID from step 1.2 and push.

## 3. Build
Codemagic → the app → **Start new build** → branch `claude/underground-scan-ai-app-rzawtt` → workflow **iOS → TestFlight**. It takes about 20–30 minutes.

## 4. Install on the iPhone
1. App Store Connect → the app → **TestFlight**. The build appears after Apple's processing (10–30 min).
2. **Internal Testing → +** → create a group, add yourself (your Apple ID e-mail must be a user of the team).
3. On the iPhone, open the invitation e-mail or the **TestFlight** app → **Install**.

Internal testers (up to 100 team members) need no Apple review. External testers need a short beta review.

## Demo mode or Firebase
Without anything else, the build runs in **demo mode** (local data, labelled DEMO). For a build connected to your Firebase project:
1. Register the iOS app in Firebase.
2. In Codemagic → **Environment variables**, create the group **`firebase`** with the variable **`FIREBASE_JSON`**. Its value is the content of your `config/firebase.json`; tick *Secret*.
3. Uncomment the `groups:` lines in `codemagic.yaml`.

The build is then compiled with `REQUIRE_FIREBASE=true`.

## What to test first on the iPhone
- camera and GPS;
- **AR** (iPhone 13 supports ARKit): this has never been run on a device, see [AR.md](AR.md);
- leave the app with a capture pending, then reopen it and send;
- generate and share a PDF report.
