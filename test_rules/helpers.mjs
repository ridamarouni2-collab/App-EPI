import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { doc, collection, writeBatch, serverTimestamp, runTransaction } from 'firebase/firestore';

export const PROJECT = 'demo-underground-scan';

export async function makeEnv() {
  return initializeTestEnvironment({
    projectId: PROJECT,
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 },
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 9199 },
  });
}

export const db = (env, uid, role) =>
  env.authenticatedContext(uid, role ? { role } : {}).firestore();

/** Same write shape as FirestoreRecordRepository.create in the app. */
export async function createRecord(fs, coll, fields, { uid, role, siteId = 'site-1', id, auditOverride = {}, skipAudit = false, metaOverride = {} }) {
  const ref = id ? doc(fs, coll, id) : doc(collection(fs, coll));
  const audit = doc(collection(fs, 'audit_logs'));
  const batch = writeBatch(fs);
  batch.set(ref, {
    ...fields,
    site_id: siteId,
    created_by: uid, created_at: serverTimestamp(),
    updated_by: uid, updated_at: serverTimestamp(),
    last_audit_id: audit.id,
    ...metaOverride,
  });
  if (!skipAudit) {
    batch.set(audit, {
      action: 'create', collection: coll, document_id: ref.id, site_id: siteId,
      actor_id: uid, actor_role: role, label: 'x', changes: {}, at: serverTimestamp(),
      ...auditOverride,
    });
  }
  await batch.commit();
  return ref;
}

/** Same write shape as FirestoreRecordRepository.update. */
export async function updateRecord(fs, coll, id, changes, { uid, role, skipAudit = false }) {
  const ref = doc(fs, coll, id);
  const audit = doc(collection(fs, 'audit_logs'));
  const batch = writeBatch(fs);
  batch.update(ref, { ...changes, updated_by: uid, updated_at: serverTimestamp(), last_audit_id: audit.id });
  if (!skipAudit) {
    batch.set(audit, {
      action: 'update', collection: coll, document_id: id, site_id: 'site-1',
      actor_id: uid, actor_role: role, label: 'x', changes: {}, at: serverTimestamp(),
    });
  }
  await batch.commit();
}

export async function deleteRecord(fs, coll, id, { uid, role }) {
  const batch = writeBatch(fs);
  batch.delete(doc(fs, coll, id));
  batch.set(doc(fs, 'audit_logs', `delete_${coll}_${id}`), {
    action: 'delete', collection: coll, document_id: id, site_id: 'site-1',
    actor_id: uid, actor_role: role, label: 'x', changes: {}, at: serverTimestamp(),
  });
  await batch.commit();
}

export const network = (over = {}) => ({
  pipe_id: 'EF-01', material: 'pehd', diameter_mm: 63, coordinate_system: 'local_site',
  route_coordinates: [], known_depth: null, depth_reference: null,
  source_type: 'visual_observation', verification_status: 'suspected',
  comments: null, attached_images: [], ...over,
});
