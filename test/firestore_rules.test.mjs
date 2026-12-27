// Run against a disposable local emulator only; never contacts live Firebase.
// firebase emulators:exec --only firestore --project demo-trackr "node --test test/firestore_rules.test.mjs"
import { before, test } from 'node:test';
import assert from 'node:assert/strict';

const project = 'demo-trackr';
const base = `http://127.0.0.1:8080/v1/projects/${project}/databases/(default)/documents`;
const prefix = `rules-${Date.now()}`;
const original = {
  name: 'Read', color: 0, days: 127, createdOn: '2026-12-01',
  reminderMinutes: null, schedules: { '2026-12-01': 127 },
  scheduleOn: '2026-12-01', completions: {}, completionOn: null,
};
function token(uid) {
  const now = Math.floor(Date.now() / 1000);
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  return `${encode({ alg: 'none', typ: 'JWT' })}.${encode({
    aud: project, iss: `https://securetoken.google.com/${project}`,
    sub: uid, user_id: uid, iat: now, auth_time: now, exp: now + 3600,
    firebase: { identities: {}, sign_in_provider: 'custom' },
  })}.`;
}
function value(v) {
  if (v === null) return { nullValue: null };
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return { integerValue: String(v) };
  return { mapValue: { fields: Object.fromEntries(Object.entries(v).map(([k, x]) => [k, value(x)])) } };
}
async function request(method, path, uid, data, masks = []) {
  const query = masks.length ? `?${masks.map((m) => `updateMask.fieldPaths=${encodeURIComponent(m)}`).join('&')}` : '';
  const headers = { 'Content-Type': 'application/json' };
  if (uid) headers.Authorization = `Bearer ${uid === 'ADMIN' ? 'owner' : token(uid)}`;
  const response = await fetch(`${base}/${path}${query}`, {
    method, headers, body: data ? JSON.stringify({ fields: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, value(v)])) }) : undefined,
  });
  return { status: response.status, body: await response.json().catch(() => ({})) };
}
const path = (owner, name) => `users/${owner}/habits/${prefix}-${name}`;
async function allowed(result) { assert.equal(result.status, 200, JSON.stringify(result.body)); }
async function denied(result) { assert.equal(result.status, 403, JSON.stringify(result.body)); }
before(async () => {
  // A live Firebase project cannot be reached through this fixed loopback URL.
  const response = await fetch('http://127.0.0.1:8080/');
  assert.ok(response.status < 500, 'Start the local Firestore emulator first.');
  await allowed(await request('PATCH', path('alice', 'seed'), 'ADMIN', original));
});

test('owner can create/read/list/update/delete its own valid habits', async () => {
  const p = path('alice', 'own');
  await allowed(await request('PATCH', p, 'alice', original));
  await allowed(await request('GET', p, 'alice'));
  await allowed(await request('GET', 'users/alice/habits', 'alice'));
  await allowed(await request('PATCH', p, 'alice', { ...original, name: 'Read books', color: 3 }));
  await allowed(await request('DELETE', p, 'alice'));
});
test('unauthenticated reads, list queries and writes are denied', async () => {
  await denied(await request('GET', path('alice', 'seed')));
  await denied(await request('GET', 'users/alice/habits'));
  await denied(await request('PATCH', path('alice', 'anonymous'), null, original));
  await denied(await request('DELETE', path('alice', 'seed')));
});
test('another user cannot read/list/create/update/delete owner data', async () => {
  await denied(await request('GET', path('alice', 'seed'), 'bob'));
  await denied(await request('GET', 'users/alice/habits', 'bob'));
  await denied(await request('PATCH', path('alice', 'foreign'), 'bob', original));
  await denied(await request('PATCH', path('alice', 'seed'), 'bob', { ...original, name: 'Hacked' }));
  await denied(await request('DELETE', path('alice', 'seed'), 'bob'));
});
test('malformed fields and unknown fields are rejected even for owner', async () => {
  for (const [name, change] of Object.entries({
    empty: { name: '' }, long: { name: 'x'.repeat(101) }, color: { color: 5 },
    days: { days: 0 }, time: { reminderMinutes: 1440 }, extra: { owner: 'bob' },
    history: { completions: { '2026-12-01': true } },
    schedule: { schedules: { '2026-12-01': 'invalid' } },
  })) {
    await denied(await request('PATCH', path('alice', name), 'alice', { ...original, ...change }));
  }
});
test('schedule edits retain past schedule entries and creation date', async () => {
  const p = path('alice', 'schedule-edit');
  await allowed(await request('PATCH', p, 'alice', original));
  const edited = { ...original, days: 31, scheduleOn: '2026-12-13',
    schedules: { ...original.schedules, '2026-12-13': 31 } };
  await allowed(await request('PATCH', p, 'alice', edited));
  await denied(await request('PATCH', p, 'alice', { ...edited, createdOn: '2026-11-01' }));
  await denied(await request('PATCH', p, 'alice', { ...edited, schedules: { '2026-12-13': 31 } }));
});
test('date-specific writes preserve other completions and support undo', async () => {
  const p = path('alice', 'dates');
  await allowed(await request('PATCH', p, 'alice', original));
  for (const date of ['2026-12-12', '2026-12-13']) {
    await allowed(await request('PATCH', p, 'alice', { completionOn: date, completions: { [date]: true } },
      ['completionOn', `completions.\`${date}\``]));
  }
  const data = await request('GET', p, 'alice');
  assert.equal(Object.keys(data.body.fields.completions.mapValue.fields).length, 2);
  await allowed(await request('PATCH', p, 'alice', { completionOn: '2026-12-13' },
    ['completionOn', 'completions.`2026-12-13`']));
  const undone = await request('GET', p, 'alice');
  assert.equal(Object.keys(undone.body.fields.completions.mapValue.fields).length, 1);
  await denied(await request('PATCH', p, 'alice', { completionOn: '2026-12-12', completions: { '2026-12-12': false } },
    ['completionOn', 'completions.`2026-12-12`']));
  await allowed(await request('PATCH', p, 'alice', { completionOn: '2026-12-12', completions: { '2026-12-12': 'skipped' } },
    ['completionOn', 'completions.`2026-12-12`']));
});
test('unscoped collections and profile documents are denied', async () => {
  await denied(await request('GET', 'users', 'alice'));
  await denied(await request('PATCH', 'users/alice', 'alice', { name: 'Alice' }));
  await denied(await request('PATCH', 'habits/unscoped', 'alice', original));
});
