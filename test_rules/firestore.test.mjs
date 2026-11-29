import { test, before, after, beforeEach } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, serverTimestamp } from 'firebase/firestore';
import { makeEnv, db, createRecord, updateRecord, deleteRecord, network } from './helpers.mjs';

let env;
before(async () => { env = await makeEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearFirestore(); });

const as = (uid, role) => ({ fs: db(env, uid, role), opts: { uid, role } });

async function seed(path, data) {
  await env.withSecurityRulesDisabled(async (ctx) => setDoc(doc(ctx.firestore(), path), data));
}

// ---------- Authentication & roles ----------
test('unauthenticated users can read nothing', async () => {
  const fs = env.unauthenticatedContext().firestore();
  await assertFails(getDocs(collection(fs, 'pipe_networks')));
});

test('signed-in users without a role (pending) are locked out', async () => {
  const { fs, opts } = as('pending', null);
  await assertFails(getDocs(collection(fs, 'pipe_networks')));
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'pending' }, { ...opts, role: 'inspector' }));
});

test('an inspector can create a scan session with audit entry', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await assertSucceeds(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' }, opts));
});

// ---------- Mandatory audit trail & metadata ----------
test('writes without an audit entry are rejected', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' }, { ...opts, skipAudit: true }));
});

test('audit entry must describe the written document', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, auditOverride: { document_id: 'another-doc' } }));
});

test('audit entry cannot impersonate another actor or role', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, auditOverride: { actor_id: 'someone-else' } }));
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, auditOverride: { actor_role: 'administrator' } }));
});

test('created_by must be the caller and timestamps server-set', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, metaOverride: { created_by: 'other' } }));
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, metaOverride: { created_at: new Date(2020, 1, 1) } }));
  await assertFails(createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' },
    { ...opts, siteId: '' }));
});

test('audit logs are immutable and readable by members', async () => {
  const { fs, opts } = as('insp', 'inspector');
  await createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' }, opts);
  const logs = await assertSucceeds(getDocs(collection(fs, 'audit_logs')));
  const id = logs.docs[0].id;
  const admin = db(env, 'adm', 'administrator');
  await assertFails(updateDoc(doc(admin, 'audit_logs', id), { label: 'tampered' }));
  await assertFails(deleteDoc(doc(admin, 'audit_logs', id)));
});

test('updates must reference a new audit entry; creation metadata is immutable', async () => {
  const { fs, opts } = as('insp', 'inspector');
  const ref = await createRecord(fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp', notes: null }, opts);
  await assertSucceeds(updateRecord(fs, 'scan_sessions', ref.id, { notes: 'ok' }, opts));
  await assertFails(updateRecord(fs, 'scan_sessions', ref.id, { notes: 'no audit' }, { ...opts, skipAudit: true }));
  await assertFails(updateRecord(fs, 'scan_sessions', ref.id, { created_by: 'hacker' }, opts));
  await assertFails(updateRecord(fs, 'scan_sessions', ref.id, { site_id: 'site-2' }, opts));
});

test('only administrators delete, and only with a deletion audit entry', async () => {
  const insp = as('insp', 'inspector');
  const ref = await createRecord(insp.fs, 'scan_sessions', { reference: 'S1', inspector_id: 'insp' }, insp.opts);
  await assertFails(deleteRecord(insp.fs, 'scan_sessions', ref.id, insp.opts));
  const admin = as('adm', 'administrator');
  await assertFails(deleteDoc(doc(admin.fs, 'scan_sessions', ref.id)));
  await assertSucceeds(deleteRecord(admin.fs, 'scan_sessions', ref.id, admin.opts));
});

// ---------- Evidence rules ----------
test('a known depth requires a validated source', async () => {
  const { fs, opts } = as('mnt', 'maintenance');
  await assertFails(createRecord(fs, 'pipe_networks',
    network({ known_depth: 0.8, source_type: 'visual_observation' }), opts));
  await assertFails(createRecord(fs, 'pipe_networks',
    network({ known_depth: 0.8, source_type: 'ai_hypothesis' }), opts));
  await assertSucceeds(createRecord(fs, 'pipe_networks',
    network({ known_depth: 0.8, depth_reference: 'DWG-12', source_type: 'engineering_drawing', verification_status: 'documented' }), opts));
});

test('an AI hypothesis can never be documented or physically verified', async () => {
  const { fs, opts } = as('adm', 'administrator');
  await assertFails(createRecord(fs, 'pipe_networks',
    network({ source_type: 'ai_hypothesis', verification_status: 'physically_verified' }), opts));
  await assertFails(createRecord(fs, 'pipe_segments',
    network({ source_type: 'ai_hypothesis', verification_status: 'documented' }), opts));
  const ref = await createRecord(fs, 'pipe_networks', network({ source_type: 'ai_hypothesis' }), opts);
  await assertFails(updateRecord(fs, 'pipe_networks', ref.id, { verification_status: 'physically_verified' }, opts));
  // Confirming requires changing the source to a field verification.
  await assertSucceeds(updateRecord(fs, 'pipe_networks', ref.id,
    { verification_status: 'physically_verified', source_type: 'field_verification' }, opts));
});

test('inspectors record hypotheses; confirming needs maintenance / HSE / admin', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'pipe_networks',
    network({ source_type: 'field_verification', verification_status: 'physically_verified' }), insp.opts));
  const ref = await createRecord(insp.fs, 'pipe_networks', network(), insp.opts);
  await assertFails(updateRecord(insp.fs, 'pipe_networks', ref.id,
    { verification_status: 'physically_verified', source_type: 'field_verification' }, insp.opts));
  const mnt = as('mnt', 'maintenance');
  await assertSucceeds(updateRecord(mnt.fs, 'pipe_networks', ref.id,
    { verification_status: 'physically_verified', source_type: 'field_verification' }, mnt.opts));
});

// ---------- Role permissions ----------
test('only HSE / administrators manage risk zones', async () => {
  const zone = { code: 'RZ-1', name: 'Zone', zone_type: 'drilling_prohibited', risk_level: 'high', status: 'open',
    geometry: 'polygon', polygon: [{ x: 0, y: 0 }, { x: 4, y: 0 }, { x: 4, y: 3 }], drilling_prohibited: true, journal: [] };
  for (const role of ['inspector', 'maintenance']) {
    const { fs, opts } = as(role, role);
    await assertFails(createRecord(fs, 'risk_zones', zone, opts));
  }
  const hse = as('hse', 'hse');
  await assertSucceeds(createRecord(hse.fs, 'risk_zones', zone, hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', { ...zone, risk_level: 'extreme' }, hse.opts));
});

test('only administrators create sites, with site_id equal to the id', async () => {
  const site = { name: 'Usine', company_name: 'ACME' };
  const mnt = as('mnt', 'maintenance');
  await assertFails(createRecord(mnt.fs, 'sites', site, { ...mnt.opts, id: 's1', siteId: 's1' }));
  const adm = as('adm', 'administrator');
  await assertFails(createRecord(adm.fs, 'sites', site, { ...adm.opts, id: 's1', siteId: 'other' }));
  await assertSucceeds(createRecord(adm.fs, 'sites', site, { ...adm.opts, id: 's1', siteId: 's1' }));
});

test('inspections are validated by HSE / admin only', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'inspections', { reference: 'I1', inspector_id: 'insp', status: 'validated' }, insp.opts));
  const ref = await createRecord(insp.fs, 'inspections', { reference: 'I1', inspector_id: 'insp', status: 'completed' }, insp.opts);
  await assertFails(updateRecord(insp.fs, 'inspections', ref.id, { status: 'validated' }, insp.opts));
  const hse = as('hse', 'hse');
  await assertSucceeds(updateRecord(hse.fs, 'inspections', ref.id, { status: 'validated' }, hse.opts));
});

test('responsible person updates progress but cannot validate their own action', async () => {
  const hse = as('hse', 'hse');
  const ref = await createRecord(hse.fs, 'corrective_actions',
    { title: 'Marquer zone', responsible_name: 'Tech', responsible_uid: 'tech', status: 'open', description: null, validated_by: null }, hse.opts);
  const tech = as('tech', 'maintenance');
  await assertSucceeds(updateRecord(tech.fs, 'corrective_actions', ref.id, { status: 'done' }, tech.opts));
  await assertFails(updateRecord(tech.fs, 'corrective_actions', ref.id, { status: 'validated', validated_by: 'tech' }, tech.opts));
  await assertFails(updateRecord(tech.fs, 'corrective_actions', ref.id, { responsible_uid: 'someone' }, tech.opts));
  await assertFails(updateRecord(hse.fs, 'corrective_actions', ref.id, { status: 'validated', validated_by: 'tech' }, hse.opts));
  await assertSucceeds(updateRecord(hse.fs, 'corrective_actions', ref.id, { status: 'validated', validated_by: 'hse' }, hse.opts));
});

test('scan image binary references are immutable', async () => {
  const { fs, opts } = as('insp', 'inspector');
  const img = {
    session_id: 's', storage_path: 'sites/site-1/scan_sessions/s/a.jpg', content_type: 'image/jpeg',
    size_bytes: 10, sha256: 'a'.repeat(64), media_type: 'photo', caption: null,
  };
  await assertFails(createRecord(fs, 'scan_images', { ...img, storage_path: 'sites/other/scan_sessions/s/a.jpg' }, opts));
  const ref = await createRecord(fs, 'scan_images', img, opts);
  await assertSucceeds(updateRecord(fs, 'scan_images', ref.id, { caption: 'regard' }, opts));
  await assertFails(updateRecord(fs, 'scan_images', ref.id, { sha256: 'b'.repeat(64) }, opts));
});

// ---------- Users ----------
test('users read their profile but cannot change their role', async () => {
  await seed('users/u1', { email: 'u1@x.com', display_name: 'U1', role: 'inspector', active: true, updated_at: new Date() });
  const fs = db(env, 'u1', 'inspector');
  await assertSucceeds(getDoc(doc(fs, 'users/u1')));
  await assertFails(getDoc(doc(fs, 'users/u2')));
  await assertFails(updateDoc(doc(fs, 'users/u1'), { role: 'administrator', updated_at: serverTimestamp() }));
  await assertFails(updateDoc(doc(fs, 'users/u1'), { active: false, updated_at: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(fs, 'users/u1'), { display_name: 'New', updated_at: serverTimestamp() }));
  await assertFails(setDoc(doc(fs, 'users/u3'), { email: 'x', role: 'administrator' }));
});

test('administrators list users; others cannot', async () => {
  await seed('users/u1', { email: 'u1@x.com', role: 'inspector' });
  await assertSucceeds(getDocs(collection(db(env, 'adm', 'administrator'), 'users')));
  await assertFails(getDocs(collection(db(env, 'hse', 'hse'), 'users')));
});

test('unknown collections are closed', async () => {
  await assertFails(setDoc(doc(db(env, 'adm', 'administrator'), 'anything/x'), { a: 1 }));
});

// ---------- Phase 3: scan sessions & annotations ----------
const photo = (over = {}) => ({
  session_id: 's', storage_path: 'sites/site-1/scan_sessions/s/a.jpg', content_type: 'image/jpeg',
  size_bytes: 10, sha256: 'a'.repeat(64), media_type: 'photo', caption: null,
  capture_source: 'camera', annotations: [], captured_at: new Date(2026, 10, 28), position: null, ...over,
});
const arrow = { kind: 'arrow', points: [{ x: 0.1, y: 0.1 }, { x: 0.5, y: 0.5 }], color: 4294090770 };

test('creator and HSE annotate a photo; other inspectors cannot', async () => {
  const insp = as('insp', 'inspector');
  const ref = await createRecord(insp.fs, 'scan_images', photo(), insp.opts);
  await assertSucceeds(updateRecord(insp.fs, 'scan_images', ref.id, { annotations: [arrow] }, insp.opts));
  const other = as('insp2', 'inspector');
  await assertFails(updateRecord(other.fs, 'scan_images', ref.id, { annotations: [] }, other.opts));
  const hse = as('hse', 'hse');
  await assertSucceeds(updateRecord(hse.fs, 'scan_images', ref.id, { annotations: [arrow, arrow] }, hse.opts));
});

test('annotations are bounded and only on photos; provenance is immutable', async () => {
  const insp = as('insp', 'inspector');
  const ref = await createRecord(insp.fs, 'scan_images', photo(), insp.opts);
  await assertFails(updateRecord(insp.fs, 'scan_images', ref.id,
    { annotations: Array.from({ length: 101 }, () => arrow) }, insp.opts));
  await assertFails(updateRecord(insp.fs, 'scan_images', ref.id, { capture_source: 'gallery' }, insp.opts));
  await assertFails(updateRecord(insp.fs, 'scan_images', ref.id, { captured_at: new Date(2020, 1, 1) }, insp.opts));
  await assertFails(createRecord(insp.fs, 'scan_images',
    photo({ media_type: 'video', content_type: 'video/mp4', annotations: [arrow] }), insp.opts));
  await assertFails(createRecord(insp.fs, 'scan_images', photo({ capture_source: 'internet' }), insp.opts));
});

test('a session is opened for oneself and closed by its creator or HSE', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'scan_sessions',
    { reference: 'S', inspector_id: 'someone-else', status: 'open' }, insp.opts));
  const ref = await createRecord(insp.fs, 'scan_sessions',
    { reference: 'S', inspector_id: 'insp', inspector_name: 'Inès', status: 'open', ended_at: null }, insp.opts);
  const other = as('mnt', 'maintenance');
  await assertFails(updateRecord(other.fs, 'scan_sessions', ref.id, { status: 'closed' }, other.opts));
  await assertSucceeds(updateRecord(insp.fs, 'scan_sessions', ref.id, { status: 'closed', ended_at: new Date() }, insp.opts));
});

// ---------- Phase 4: visual hypotheses ----------
const obs = (over = {}) => ({
  image_id: 'img-1', session_id: 's', indicator: 'inspection_cover', origin: 'automatic',
  box: { x: 0.2, y: 0.2, w: 0.3, h: 0.3 }, confidence: 0.42, method: 'surface-cv', method_version: '1.0.0',
  details: {}, position: null, review_status: 'pending', reviewed_by: null, review_comment: null,
  comment: null, source_type: 'ai_hypothesis', verification_status: 'suspected', ...over,
});

test('any member records hypotheses; they can only be suspected', async () => {
  const insp = as('insp', 'inspector');
  await assertSucceeds(createRecord(insp.fs, 'ai_observations', obs(), insp.opts));
  for (const v of ['documented', 'physically_verified']) {
    await assertFails(createRecord(insp.fs, 'ai_observations', obs({ verification_status: v }), insp.opts));
  }
  const adm = as('adm', 'administrator');
  await assertFails(createRecord(adm.fs, 'ai_observations', obs({ verification_status: 'physically_verified' }), adm.opts));
});

test('automatic results need a score in 0..1; manual ones have none', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'ai_observations', obs({ confidence: null }), insp.opts));
  await assertFails(createRecord(insp.fs, 'ai_observations', obs({ confidence: 1.4 }), insp.opts));
  await assertFails(createRecord(insp.fs, 'ai_observations', obs({ source_type: 'field_verification' }), insp.opts));
  await assertFails(createRecord(insp.fs, 'ai_observations',
    obs({ origin: 'manual', source_type: 'visual_observation', confidence: 0.9 }), insp.opts));
  await assertSucceeds(createRecord(insp.fs, 'ai_observations',
    obs({ origin: 'manual', source_type: 'visual_observation', confidence: null, indicator: 'concrete_repair' }), insp.opts));
  await assertFails(createRecord(insp.fs, 'ai_observations', obs({ box: { x: 0.8, y: 0, w: 0.5, h: 0.2 } }), insp.opts));
  await assertFails(createRecord(insp.fs, 'ai_observations', obs({ review_status: 'confirmed_visual', reviewed_by: 'insp' }), insp.opts));
});

test('reviews are by maintenance / HSE / admin and only change review fields', async () => {
  const insp = as('insp', 'inspector');
  const ref = await createRecord(insp.fs, 'ai_observations', obs(), insp.opts);
  await assertFails(updateRecord(insp.fs, 'ai_observations', ref.id,
    { review_status: 'confirmed_visual', reviewed_by: 'insp' }, insp.opts));
  const hse = as('hse', 'hse');
  await assertFails(updateRecord(hse.fs, 'ai_observations', ref.id,
    { review_status: 'confirmed_visual', reviewed_by: 'insp' }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'ai_observations', ref.id,
    { review_status: 'confirmed_visual', reviewed_by: 'hse', confidence: 0.99 }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'ai_observations', ref.id,
    { review_status: 'dismissed', reviewed_by: 'hse' }, hse.opts), 'dismissed must be rejected');
  await assertSucceeds(updateRecord(hse.fs, 'ai_observations', ref.id,
    { review_status: 'dismissed', reviewed_by: 'hse', verification_status: 'rejected' }, hse.opts));
});

// ---------- Phase 5: mapping documentation ----------
test('reference points are managed by maintenance / HSE / admin', async () => {
  const pt = { name: 'Poteau C4', point: { x: 12.5, y: 8 }, description: null, position: null };
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'map_references', pt, insp.opts));
  const mnt = as('mnt', 'maintenance');
  await assertSucceeds(createRecord(mnt.fs, 'map_references', pt, mnt.opts));
  await assertFails(createRecord(mnt.fs, 'map_references', { ...pt, name: '' }, mnt.opts));
});

test('drawings: documentation roles only, file is immutable, calibration may change', async () => {
  const drawing = {
    name: 'Plan RDC', drawing_number: 'P-104', revision: 'C', storage_path: 'sites/site-1/drawings/d1.png',
    content_type: 'image/png', sha256: 'c'.repeat(64), width_px: 640, height_px: 480, calibration: null,
  };
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'site_drawings', drawing, insp.opts));
  const hse = as('hse', 'hse');
  await assertFails(createRecord(hse.fs, 'site_drawings', { ...drawing, storage_path: 'sites/other/drawings/d1.png' }, hse.opts));
  const ref = await createRecord(hse.fs, 'site_drawings', drawing, hse.opts);
  await assertSucceeds(updateRecord(hse.fs, 'site_drawings', ref.id, {
    calibration: { image_a: { x: 0, y: 480 }, local_a: { x: 0, y: 0 }, image_b: { x: 640, y: 480 }, local_b: { x: 32, y: 0 } },
  }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'site_drawings', ref.id, { sha256: 'd'.repeat(64) }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'site_drawings', ref.id, { width_px: 10 }, hse.opts));
});

test('network depth / status rules still hold for routes drawn on the map', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'pipe_networks',
    network({ route_coordinates: [{ x: 0, y: 0 }, { x: 5, y: 0 }], source_type: 'engineering_drawing', verification_status: 'documented' }), insp.opts));
  const mnt = as('mnt', 'maintenance');
  await assertSucceeds(createRecord(mnt.fs, 'pipe_networks',
    network({ route_coordinates: [{ x: 0, y: 0 }, { x: 5, y: 0 }], start_label: 'V12', end_label: 'R3',
      source_type: 'engineering_drawing', verification_status: 'documented', known_depth: 0.8, depth_reference: 'P-104' }), mnt.opts));
});

// ---------- Phase 6: HSE zones ----------
const zoneDoc = (over = {}) => ({
  code: 'NP-1', name: 'Corridor', zone_type: 'drilling_prohibited', risk_level: 'critical', status: 'open',
  geometry: 'corridor', polygon: [], corridor_route: [{ x: 0, y: 0 }, { x: 10, y: 0 }], buffer_m: 1.5,
  drilling_prohibited: true, journal: [], ...over,
});

test('zone geometry and drilling flag are validated', async () => {
  const hse = as('hse', 'hse');
  await assertSucceeds(createRecord(hse.fs, 'risk_zones', zoneDoc(), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ buffer_m: 0 }), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ buffer_m: 50 }), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ corridor_route: [{ x: 0, y: 0 }] }), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ geometry: 'polygon', polygon: [{ x: 0, y: 0 }, { x: 1, y: 1 }] }), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ drilling_prohibited: false }), hse.opts));
  await assertFails(createRecord(hse.fs, 'risk_zones', zoneDoc({ status: 'closed' }), hse.opts));
});

test('zone log is append-only and geometry is frozen', async () => {
  const hse = as('hse', 'hse');
  const ref = await createRecord(hse.fs, 'risk_zones', zoneDoc(), hse.opts);
  const entry = { by: 'hse', by_name: 'HSE', at: new Date(), text: 'Zone balisée' };
  await assertSucceeds(updateRecord(hse.fs, 'risk_zones', ref.id, { journal: [entry] }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'risk_zones', ref.id, { journal: [] }, hse.opts));
  await assertFails(updateRecord(hse.fs, 'risk_zones', ref.id, { buffer_m: 0.5 }, hse.opts));
  await assertSucceeds(updateRecord(hse.fs, 'risk_zones', ref.id, { status: 'closed' }, hse.opts));
  const mnt = as('mnt', 'maintenance');
  await assertFails(updateRecord(mnt.fs, 'risk_zones', ref.id, { status: 'open' }, mnt.opts));
});

// ---------- Phase 7: reports & thumbnails ----------
const report = (over = {}) => ({
  reference: 'RPT-20261128-100000', title: 'Rapport', storage_path: 'sites/site-1/reports/r1.pdf',
  sha256: 'c'.repeat(64), ...over,
});

test('reports point to a PDF of their own site and are immutable', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'reports', report({ storage_path: 'sites/other/reports/r1.pdf' }), insp.opts));
  await assertFails(createRecord(insp.fs, 'reports', report({ storage_path: 'sites/site-1/reports/r1.html' }), insp.opts));
  await assertFails(createRecord(insp.fs, 'reports', report({ sha256: 'xyz' }), insp.opts));
  const ref = await createRecord(insp.fs, 'reports', report(), insp.opts);
  await assertFails(updateRecord(insp.fs, 'reports', ref.id, { sha256: 'd'.repeat(64) }, insp.opts));
  await assertFails(updateRecord(insp.fs, 'reports', ref.id, { storage_path: 'sites/site-1/reports/r2.pdf' }, insp.opts));
  const other = as('insp2', 'inspector');
  await assertFails(updateRecord(other.fs, 'reports', ref.id, { title: 'x' }, other.opts));
});

test('photo thumbnails stay inside the site and are fixed at capture', async () => {
  const insp = as('insp', 'inspector');
  await assertFails(createRecord(insp.fs, 'scan_images', photo({ thumbnail_path: 'sites/other/scan_sessions/s/a_thumb' }), insp.opts));
  const ref = await createRecord(insp.fs, 'scan_images', photo({ thumbnail_path: 'sites/site-1/scan_sessions/s/a_thumb' }), insp.opts);
  await assertFails(updateRecord(insp.fs, 'scan_images', ref.id, { thumbnail_path: 'sites/site-1/scan_sessions/s/b_thumb' }, insp.opts));
  await assertSucceeds(createRecord(insp.fs, 'scan_images', photo(), insp.opts));
});
