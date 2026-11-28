/**
 * One-time bootstrap of the first administrator (nobody can call
 * setUserRole before an administrator exists).
 *
 * Usage, from functions/ with credentials of YOUR project:
 *   export GOOGLE_APPLICATION_CREDENTIALS=/secure/path/service-account.json
 *   npm run build && npm run bootstrap-admin -- admin@your-company.com
 *
 * Never commit the service-account key.
 */
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";

async function main(): Promise<void> {
  const email = process.argv[2];
  if (!email) {
    console.error("Usage: npm run bootstrap-admin -- <email>");
    process.exit(1);
  }
  initializeApp();
  const user = await getAuth().getUserByEmail(email);
  await getAuth().setCustomUserClaims(user.uid, { ...(user.customClaims ?? {}), role: "administrator" });
  await getFirestore().collection("users").doc(user.uid).set(
    {
      email: user.email ?? email,
      display_name: user.displayName ?? email.split("@")[0],
      role: "administrator",
      active: true,
      updated_at: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
  await getFirestore().collection("audit_logs").add({
    action: "role_change",
    collection: "users",
    document_id: user.uid,
    site_id: "",
    actor_id: "bootstrap-script",
    actor_role: "system",
    label: email,
    changes: { role: { from: user.customClaims?.role ?? null, to: "administrator" } },
    at: FieldValue.serverTimestamp(),
  });
  console.log(`${email} is now administrator. They must sign in again.`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
