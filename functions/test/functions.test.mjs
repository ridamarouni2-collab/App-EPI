// Integration tests: run inside `firebase emulators:exec` (auth, functions, firestore).
import { test, before } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp as initAdmin } from 'firebase-admin/app';
import { getAuth as adminAuth } from 'firebase-admin/auth';
import { getFirestore as adminDb } from 'firebase-admin/firestore';
import { initializeApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, signInWithEmailAndPassword, signOut } from 'firebase/auth';
import { getFunctions, connectFunctionsEmulator, httpsCallable } from 'firebase/functions';

const PROJECT = process.env.GCLOUD_PROJECT || 'demo-underground-scan';
initAdmin({ projectId: PROJECT });
const client = initializeApp({ projectId: PROJECT, apiKey: 'demo-key' });
const auth = getAuth(client);
connectAuthEmulator(auth, `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`, { disableWarnings: true });
const fns = getFunctions(client, 'europe-west1');
const [fh, fp] = (process.env.FUNCTIONS_EMULATOR_HOST || '127.0.0.1:5001').replace('http://', '').split(':');
connectFunctionsEmulator(fns, fh, Number(fp));

const call = (name, data) => httpsCallable(fns, name)(data);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitFor(fn, ms = 10000) {
  const end = Date.now() + ms;
  for (;;) {
    const v = await fn();
    if (v) return v;
    if (Date.now() > end) throw new Error('timeout');
    await sleep(200);
  }
}

let adminUid, bobUid;
before(async () => {
  const a = await adminAuth().createUser({ email: 'admin@acme.test', password: 'Passw0rd!' });
  const b = await adminAuth().createUser({ email: 'bob@acme.test', password: 'Passw0rd!' });
  adminUid = a.uid; bobUid = b.uid;
  await adminAuth().setCustomUserClaims(adminUid, { role: 'administrator' });
});

async function signInAs(email) {
  await signOut(auth);
  await signInWithEmailAndPassword(auth, email, 'Passw0rd!');
}

async function expectCode(promise, code) {
  await assert.rejects(promise, (e) => e.code === `functions/${code}`);
}

test('new accounts get a profile without any role', async () => {
  const snap = await waitFor(async () => {
    const s = await adminDb().doc(`users/${bobUid}`).get();
    return s.exists ? s : null;
  });
  assert.equal(snap.data().role, null);
  assert.equal(snap.data().email, 'bob@acme.test');
});

test('non-administrators cannot assign roles', async () => {
  await signInAs('bob@acme.test');
  await expectCode(call('setUserRole', { uid: bobUid, role: 'administrator' }), 'permission-denied');
});

test('administrator assigns a role: claim, profile and audit entry', async () => {
  await signInAs('admin@acme.test');
  await call('setUserRole', { uid: bobUid, role: 'inspector' });
  const user = await adminAuth().getUser(bobUid);
  assert.equal(user.customClaims.role, 'inspector');
  const profile = await adminDb().doc(`users/${bobUid}`).get();
  assert.equal(profile.data().role, 'inspector');
  const audit = await adminDb().collection('audit_logs')
    .where('document_id', '==', bobUid).where('action', '==', 'role_change').get();
  assert.equal(audit.size, 1);
  assert.deepEqual(audit.docs[0].data().changes.role, { from: null, to: 'inspector' });
  assert.equal(audit.docs[0].data().actor_id, adminUid);
});

test('invalid input is rejected', async () => {
  await signInAs('admin@acme.test');
  await expectCode(call('setUserRole', { uid: bobUid, role: 'superuser' }), 'invalid-argument');
  await expectCode(call('setUserRole', { role: 'hse' }), 'invalid-argument');
  await expectCode(call('setUserActive', { uid: bobUid, active: 'yes' }), 'invalid-argument');
});

test('administrators cannot lock themselves out', async () => {
  await signInAs('admin@acme.test');
  await expectCode(call('setUserRole', { uid: adminUid, role: 'hse' }), 'failed-precondition');
  await expectCode(call('setUserActive', { uid: adminUid, active: false }), 'failed-precondition');
});

test('administrator disables then re-enables an account', async () => {
  await signInAs('admin@acme.test');
  await call('setUserActive', { uid: bobUid, active: false });
  assert.equal((await adminAuth().getUser(bobUid)).disabled, true);
  assert.equal((await adminDb().doc(`users/${bobUid}`).get()).data().active, false);
  await call('setUserActive', { uid: bobUid, active: true });
  assert.equal((await adminAuth().getUser(bobUid)).disabled, false);
});

test('revoking a role removes the claim', async () => {
  await signInAs('admin@acme.test');
  await call('setUserRole', { uid: bobUid, role: null });
  assert.equal((await adminAuth().getUser(bobUid)).customClaims.role, undefined);
});
