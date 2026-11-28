/**
 * UNDERGROUND SCAN AI — Cloud Functions.
 *
 * Role management must run with the Admin SDK: custom claims cannot be set
 * from the client. Every change is checked (caller must be an
 * administrator, no self-lockout) and written to the audit trail.
 */
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import * as functionsV1 from "firebase-functions/v1";
import { setGlobalOptions } from "firebase-functions/v2";
import { CallableRequest, HttpsError, onCall } from "firebase-functions/v2/https";
import { isRole, Role } from "./roles";

initializeApp();
setGlobalOptions({ region: "europe-west1", maxInstances: 10 });

const db = () => getFirestore();

function requireAdmin(request: CallableRequest<unknown>): string {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign-in required.");
  if (request.auth.token.role !== "administrator") {
    throw new HttpsError("permission-denied", "Administrator role required.");
  }
  return request.auth.uid;
}

function requireUid(data: unknown): string {
  const uid = (data as { uid?: unknown } | null)?.uid;
  if (typeof uid !== "string" || uid.length === 0 || uid.length > 128) {
    throw new HttpsError("invalid-argument", "A valid uid is required.");
  }
  return uid;
}

async function writeAudit(entry: {
  action: "role_change" | "account_status_change";
  documentId: string;
  actorId: string;
  label: string;
  changes: Record<string, { from: unknown; to: unknown }>;
}): Promise<void> {
  await db().collection("audit_logs").add({
    action: entry.action,
    collection: "users",
    document_id: entry.documentId,
    site_id: "",
    actor_id: entry.actorId,
    actor_role: "administrator",
    label: entry.label,
    changes: entry.changes,
    at: FieldValue.serverTimestamp(),
  });
}

/** Assigns a role (or null to revoke access) to a user. */
export const setUserRole = onCall(async (request) => {
  const callerUid = requireAdmin(request);
  const uid = requireUid(request.data);
  const rawRole = (request.data as { role?: unknown }).role ?? null;
  if (rawRole !== null && !isRole(rawRole)) {
    throw new HttpsError("invalid-argument", "Unknown role.");
  }
  const role = rawRole as Role | null;
  if (uid === callerUid && role !== "administrator") {
    throw new HttpsError("failed-precondition", "Administrators cannot remove their own role.");
  }

  const user = await getAuth().getUser(uid);
  const previous = (user.customClaims?.role as string | undefined) ?? null;
  const claims = { ...(user.customClaims ?? {}) };
  if (role === null) delete claims.role;
  else claims.role = role;

  await getAuth().setCustomUserClaims(uid, claims);
  // Force the user to obtain a fresh token carrying the new role.
  await getAuth().revokeRefreshTokens(uid);
  await db().collection("users").doc(uid).set(
    { role, updated_at: FieldValue.serverTimestamp(), updated_by: callerUid },
    { merge: true },
  );
  await writeAudit({
    action: "role_change",
    documentId: uid,
    actorId: callerUid,
    label: user.email ?? uid,
    changes: { role: { from: previous, to: role } },
  });
  return { uid, role };
});

/** Enables or disables a user account. */
export const setUserActive = onCall(async (request) => {
  const callerUid = requireAdmin(request);
  const uid = requireUid(request.data);
  const active = (request.data as { active?: unknown }).active;
  if (typeof active !== "boolean") throw new HttpsError("invalid-argument", "active must be a boolean.");
  if (uid === callerUid && !active) {
    throw new HttpsError("failed-precondition", "Administrators cannot disable their own account.");
  }

  const user = await getAuth().updateUser(uid, { disabled: !active });
  if (!active) await getAuth().revokeRefreshTokens(uid);
  await db().collection("users").doc(uid).set(
    { active, updated_at: FieldValue.serverTimestamp(), updated_by: callerUid },
    { merge: true },
  );
  await writeAudit({
    action: "account_status_change",
    documentId: uid,
    actorId: callerUid,
    label: user.email ?? uid,
    changes: { active: { from: !active, to: active } },
  });
  return { uid, active };
});

/** Creates the profile document of a new account, without any role. */
export const createUserProfile = functionsV1
  .region("europe-west1")
  .auth.user()
  .onCreate(async (user) => {
    await db().collection("users").doc(user.uid).set(
      {
        email: user.email ?? "",
        display_name: user.displayName ?? (user.email ?? "").split("@")[0],
        role: null,
        active: true,
        site_ids: [],
        created_at: FieldValue.serverTimestamp(),
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  });
