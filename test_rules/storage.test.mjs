import { test, before, after, beforeEach } from 'node:test';
import { assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { ref, uploadBytes, getBytes, deleteObject } from 'firebase/storage';
import { makeEnv } from './helpers.mjs';

let env;
before(async () => { env = await makeEnv(); });
after(async () => { await env.cleanup(); });
beforeEach(async () => { await env.clearStorage(); });

const storage = (uid, role) => env.authenticatedContext(uid, role ? { role } : {}).storage();
const meta = (uid, extra = {}) => ({
  contentType: 'image/jpeg',
  customMetadata: { uploaded_by: uid, site_id: 'site-1', sha256: 'a'.repeat(64), ...extra },
});
let n = 0;
// Unique object per test: the emulator's clearStorage() is not reliable.
const newPath = () => `sites/site-1/scan_sessions/s1/m${Date.now()}-${n++}.jpg`;
const bytes = new Uint8Array([1, 2, 3]);

test('member uploads an attributed photo; reads it back', async () => {
  const path = newPath();
  const s = storage('insp', 'inspector');
  await assertSucceeds(uploadBytes(ref(s, path), bytes, meta('insp')));
  await assertSucceeds(getBytes(ref(s, path)));
});

test('uploads without role, with foreign attribution or wrong site are rejected', async () => {
  const path = newPath();
  await assertFails(uploadBytes(ref(storage('p', null), path), bytes, meta('p')));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), path), bytes, meta('someone')));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), path), bytes, meta('insp', { site_id: 'other' })));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), path), bytes, meta('insp', { sha256: 'nope' })));
});

test('unsupported content types are rejected', async () => {
  const path = newPath();
  const s = storage('insp', 'inspector');
  await assertFails(uploadBytes(ref(s, 'sites/site-1/scan_sessions/s1/x.exe'), bytes,
    { ...meta('insp'), contentType: 'application/octet-stream' }));
});

test('media are write-once', async () => {
  const path = newPath();
  const s = storage('insp', 'inspector');
  await uploadBytes(ref(s, path), bytes, meta('insp'));
  await assertFails(uploadBytes(ref(s, path), new Uint8Array([9]), meta('insp')));
});

test('uploader may remove a fresh orphan; others cannot delete', async () => {
  const path = newPath();
  const s = storage('insp', 'inspector');
  await uploadBytes(ref(s, path), bytes, meta('insp'));
  await assertFails(deleteObject(ref(storage('mnt', 'maintenance'), path)));
  await assertSucceeds(deleteObject(ref(s, path)));
});

test('drawings are uploaded by documentation roles only, as images', async () => {
  const p = `sites/site-1/drawings/d${Date.now()}.png`;
  const m = (uid) => ({ contentType: 'image/png', customMetadata: { uploaded_by: uid, site_id: 'site-1', sha256: 'a'.repeat(64) } });
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, m('insp')));
  await assertFails(uploadBytes(ref(storage('hse', 'hse'), p.replace('.png', '.pdf')), bytes, { ...m('hse'), contentType: 'application/pdf' }));
  await assertSucceeds(uploadBytes(ref(storage('hse', 'hse'), p), bytes, m('hse')));
  await assertFails(uploadBytes(ref(storage('hse', 'hse'), p), bytes, m('hse')), 'write-once');
});

// ---------- Phase 7: reports & thumbnails ----------
test('reports are attributed, write-once PDFs of their own site', async () => {
  const p = `sites/site-1/reports/r${Date.now()}.pdf`;
  const m = (uid, extra = {}) => ({ contentType: 'application/pdf', customMetadata: { uploaded_by: uid, site_id: 'site-1', sha256: 'a'.repeat(64), ...extra } });
  await assertFails(uploadBytes(ref(storage('p', null), p), bytes, m('p')));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, m('insp', { site_id: 'other' })));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, { ...m('insp'), contentType: 'text/html' }));
  await assertSucceeds(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, m('insp')));
  await assertSucceeds(getBytes(ref(storage('hse', 'hse'), p)));
  await assertFails(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, m('insp')), 'write-once');
  await assertFails(deleteObject(ref(storage('insp', 'inspector'), p)));
});

test('thumbnails upload next to their media', async () => {
  const p = newPath().replace('.jpg', '_thumb');
  await assertSucceeds(uploadBytes(ref(storage('insp', 'inspector'), p), bytes, meta('insp')));
});
