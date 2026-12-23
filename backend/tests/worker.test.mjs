import { test, describe } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { createHash, generateKeyPairSync, randomBytes, sign } from 'node:crypto';
import worker from '../worker/src/index.js';
import { createTestD1 } from './d1.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const schema = readFileSync(join(here, '../worker/migrations/0001_init.sql'), 'utf8');

function newEnv() {
  return { DB: createTestD1(schema), ALLOWED_ORIGIN: '' };
}

function newIdentity() {
  const { publicKey, privateKey } = generateKeyPairSync('ed25519');
  const rawPub = publicKey.export({ format: 'der', type: 'spki' }).subarray(-32);
  return { privateKey, publicKeyB64: rawPub.toString('base64') };
}

async function call(env, method, path, body, headers = {}) {
  const init = { method, headers: { 'content-type': 'application/json', ...headers } };
  if (body !== undefined) init.body = typeof body === 'string' ? body : JSON.stringify(body);
  const response = await worker.fetch(new Request(`https://sync.test/v1${path}`, init), env);
  const text = await response.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { status: response.status, json, text, headers: response.headers };
}

async function signedCall(env, path, body, device, overrides = {}) {
  const raw = overrides.raw ?? JSON.stringify(body ?? {});
  const ts = overrides.timestamp ?? Math.floor(Date.now() / 1000).toString();
  const nonce = overrides.nonce ?? randomBytes(16).toString('hex');
  const bodyHash = createHash('sha256').update(overrides.signBody ?? raw).digest('hex');
  const canonical = `POST\n/v1${path}\n${ts}\n${nonce}\n${bodyHash}`;
  const signature =
    overrides.signature ?? sign(null, Buffer.from(canonical), device.privateKey).toString('base64');
  return call(env, 'POST', path, raw, {
    Authorization: `Bearer ${device.token}`,
    'X-Device-Id': device.id,
    'X-Timestamp': ts,
    'X-Nonce': nonce,
    'X-Signature': signature,
    ...(overrides.headers ?? {}),
  });
}

async function registerAccount(env, name = 'Máy A') {
  const identity = newIdentity();
  const accountId = randomBytes(16).toString('hex');
  const recoveryVerifier = randomBytes(32).toString('hex');
  const recoveryWrap = { nonce: 'bm9uY2U=', cipherText: 'Y2lwaGVydGV4dA==', mac: 'bWFj', alg: 'AES-256-GCM' };
  const res = await call(env, 'POST', '/sync/register', {
    accountId,
    deviceName: name,
    encryptionPublicKey: randomBytes(32).toString('base64'),
    signingPublicKey: identity.publicKeyB64,
    recoveryVerifier,
    recoveryWrap,
  });
  assert.equal(res.status, 200, res.text);
  return {
    accountId,
    recoveryVerifier,
    recoveryWrap,
    device: { id: res.json.deviceId, token: res.json.deviceToken, privateKey: identity.privateKey },
  };
}

function record(overrides = {}) {
  return {
    collection: 'personal_events',
    id: 'e1',
    version: 1,
    deleted: false,
    ciphertext: randomBytes(64).toString('base64'),
    nonce: randomBytes(12).toString('base64'),
    mac: randomBytes(16).toString('base64'),
    updatedAt: 1700000000000,
    ...overrides,
  };
}

async function linkNewDevice(env, owner, name = 'Máy B') {
  const begin = await signedCall(env, '/sync/device/link', { action: 'begin' }, owner.device);
  assert.equal(begin.status, 200, begin.text);
  const code = begin.json.code;
  const identity = newIdentity();
  const join = await call(env, 'POST', '/sync/device/link', {
    action: 'join',
    code,
    deviceName: name,
    encryptionPublicKey: randomBytes(32).toString('base64'),
    signingPublicKey: identity.publicKeyB64,
  });
  assert.equal(join.status, 200, join.text);
  assert.equal(join.json.status, 'waiting');
  const inspect = await signedCall(env, '/sync/device/link', { action: 'inspect', code }, owner.device);
  assert.equal(inspect.status, 200, inspect.text);
  assert.equal(inspect.json.pendingDevice.deviceName, name);
  const wrappedKey = { nonce: 'bm9uY2U=', cipherText: randomBytes(48).toString('base64'), mac: 'bWFj' };
  const complete = await signedCall(
    env,
    '/sync/device/link',
    { action: 'complete', code, aad: `device-link:${owner.accountId}:${code}`, wrappedKey },
    owner.device,
  );
  assert.equal(complete.status, 200, complete.text);
  const claim = await call(env, 'POST', '/sync/device/link', { action: 'claim', code, deviceName: name });
  assert.equal(claim.status, 200, claim.text);
  assert.equal(claim.json.status, 'linked');
  assert.deepEqual(claim.json.wrappedKey, { aad: `device-link:${owner.accountId}:${code}`, keyEnvelope: wrappedKey });
  return { code, device: { id: claim.json.deviceId, token: claim.json.deviceToken, privateKey: identity.privateKey } };
}

describe('health', () => {
  test('GET /v1/health trả về trạng thái dịch vụ', async () => {
    const env = newEnv();
    const res = await call(env, 'GET', '/health');
    assert.equal(res.status, 200);
    assert.equal(res.json.status, 'ok');
    assert.equal(res.json.db, 'ok');
    assert.equal(res.json.apiVersion, 'v1');
    assert.equal(res.headers.get('cache-control'), 'no-store');
  });

  test('Đường dẫn lạ trả 404 JSON, sai phương thức trả 405', async () => {
    const env = newEnv();
    assert.equal((await call(env, 'POST', '/unknown', {})).status, 404);
    assert.equal((await call(env, 'GET', '/sync/push')).status, 405);
    assert.equal((await call(env, 'POST', '/sync/push', 'not-json')).status, 400);
    assert.equal((await call(env, 'POST', '/sync/push', '[1,2]')).status, 400);
  });
});

describe('đăng ký và xác thực yêu cầu', () => {
  test('Đăng ký tài khoản, từ chối trùng accountId và dữ liệu sai', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const dup = await call(env, 'POST', '/sync/register', {
      accountId: acc.accountId,
      deviceName: 'X',
      encryptionPublicKey: randomBytes(32).toString('base64'),
      signingPublicKey: newIdentity().publicKeyB64,
      recoveryVerifier: randomBytes(32).toString('hex'),
      recoveryWrap: acc.recoveryWrap,
    });
    assert.equal(dup.status, 409);
    assert.equal(dup.json.error.code, 'account_exists');
    const bad = await call(env, 'POST', '/sync/register', {
      accountId: 'short',
      encryptionPublicKey: 'abc',
      signingPublicKey: 'abc',
      recoveryVerifier: 'zz',
      recoveryWrap: {},
    });
    assert.equal(bad.status, 400);
    // Token không được lưu dạng thô.
    const rows = env.DB.db.prepare('SELECT * FROM devices').all();
    assert.equal(rows.length, 1);
    assert.notEqual(rows[0].token_hash, acc.device.token);
    assert.equal(rows[0].token_hash, createHash('sha256').update(acc.device.token).digest('hex'));
    assert.ok(!JSON.stringify(rows[0]).includes(acc.device.token));
  });

  test('Yêu cầu có chữ ký hợp lệ được chấp nhận; thiếu/sai chữ ký, sai token, hết hạn, phát lại bị từ chối', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const ok = await signedCall(env, '/sync/pull', { since: 0 }, acc.device);
    assert.equal(ok.status, 200, ok.text);
    assert.deepEqual(ok.json.records, []);
    assert.equal(ok.json.hasMore, false);

    const missing = await call(env, 'POST', '/sync/pull', { since: 0 });
    assert.equal(missing.status, 401);

    // Body bị sửa sau khi ký
    const tampered = await signedCall(env, '/sync/pull', { since: 0 }, acc.device, {
      signBody: JSON.stringify({ since: 1 }),
    });
    assert.equal(tampered.status, 401);
    assert.equal(tampered.json.error.code, 'bad_signature');

    // Sai chữ ký
    const badSig = await signedCall(env, '/sync/pull', { since: 0 }, acc.device, {
      signature: randomBytes(64).toString('base64'),
    });
    assert.equal(badSig.status, 401);
    assert.equal(badSig.json.error.code, 'bad_signature');

    // Sai token
    const badToken = await signedCall(env, '/sync/pull', { since: 0 }, { ...acc.device, token: 'deadbeef' });
    assert.equal(badToken.status, 401);
    assert.equal(badToken.json.error.code, 'unauthorized');

    // Timestamp quá cũ
    const stale = await signedCall(env, '/sync/pull', { since: 0 }, acc.device, {
      timestamp: String(Math.floor(Date.now() / 1000) - 3600),
    });
    assert.equal(stale.status, 401);
    assert.equal(stale.json.error.code, 'stale_timestamp');

    // Phát lại đúng yêu cầu (cùng nonce)
    const ts = Math.floor(Date.now() / 1000).toString();
    const nonce = randomBytes(16).toString('hex');
    const first = await signedCall(env, '/sync/pull', { since: 0 }, acc.device, { timestamp: ts, nonce });
    assert.equal(first.status, 200);
    const replay = await signedCall(env, '/sync/pull', { since: 0 }, acc.device, { timestamp: ts, nonce });
    assert.equal(replay.status, 401);
    assert.equal(replay.json.error.code, 'replayed_nonce');

    // Thiết bị không tồn tại
    const ghost = await signedCall(env, '/sync/pull', { since: 0 }, { ...acc.device, id: 'dev_missing' });
    assert.equal(ghost.status, 401);
  });
});

describe('liên kết thiết bị', () => {
  test('Luồng begin → join → inspect → complete → claim và mã một lần', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const { code, device: deviceB } = await linkNewDevice(env, acc, 'Máy B');
    assert.match(code, /^[A-Z0-9]{8}$/);

    // Claim lần hai bị từ chối
    const again = await call(env, 'POST', '/sync/device/link', { action: 'claim', code, deviceName: 'Máy B' });
    assert.equal(again.status, 409);
    assert.equal(again.json.error.code, 'link_consumed');
    // Join sau khi đã dùng cũng bị từ chối
    const joinAgain = await call(env, 'POST', '/sync/device/link', {
      action: 'join',
      code,
      deviceName: 'Máy C',
      encryptionPublicKey: randomBytes(32).toString('base64'),
      signingPublicKey: newIdentity().publicKeyB64,
    });
    assert.equal(joinAgain.status, 409);

    // Thiết bị B hoạt động
    const pullB = await signedCall(env, '/sync/pull', { since: 0 }, deviceB);
    assert.equal(pullB.status, 200);
  });

  test('Claim trước khi complete trả trạng thái waiting', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const begin = await signedCall(env, '/sync/device/link', { action: 'begin' }, acc.device);
    const code = begin.json.code;
    const join = await call(env, 'POST', '/sync/device/link', {
      action: 'join',
      code,
      deviceName: 'Máy B',
      encryptionPublicKey: randomBytes(32).toString('base64'),
      signingPublicKey: newIdentity().publicKeyB64,
    });
    assert.equal(join.status, 200);
    const claim = await call(env, 'POST', '/sync/device/link', { action: 'claim', code });
    assert.equal(claim.status, 200);
    assert.equal(claim.json.status, 'waiting');
    // Complete với AAD sai bị từ chối
    const badComplete = await signedCall(
      env,
      '/sync/device/link',
      {
        action: 'complete',
        code,
        aad: `device-link:${acc.accountId}:WRONG123`,
        wrappedKey: { nonce: 'n', cipherText: 'c', mac: 'm' },
      },
      acc.device,
    );
    assert.equal(badComplete.status, 400);
    // Thiết bị khác không inspect được mã của tài khoản khác
    const other = await registerAccount(env, 'Máy khác');
    const inspectOther = await signedCall(env, '/sync/device/link', { action: 'inspect', code }, other.device);
    assert.equal(inspectOther.status, 404);
    // Mã không tồn tại
    const notFound = await call(env, 'POST', '/sync/device/link', { action: 'join', code: 'ZZZZZZZZ', encryptionPublicKey: randomBytes(32).toString('base64'), signingPublicKey: newIdentity().publicKeyB64 });
    assert.equal(notFound.status, 404);
  });

  test('Mã liên kết hết hạn bị từ chối', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const begin = await signedCall(env, '/sync/device/link', { action: 'begin' }, acc.device);
    const code = begin.json.code;
    env.DB.db.prepare('UPDATE link_codes SET expires_at = ? WHERE code = ?').run(Math.floor(Date.now() / 1000) - 10, code);
    const join = await call(env, 'POST', '/sync/device/link', {
      action: 'join',
      code,
      deviceName: 'Máy B',
      encryptionPublicKey: randomBytes(32).toString('base64'),
      signingPublicKey: newIdentity().publicKeyB64,
    });
    assert.equal(join.status, 410);
    assert.equal(join.json.error.code, 'link_expired');
  });
});

describe('push và pull', () => {
  test('Đẩy bản ghi mới, phiên bản cũ thành xung đột, bản ghi xóa mềm, phân trang', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const r1 = record({ id: 'e1', version: 1 });
    const r2 = record({ id: 'e2', version: 1, collection: 'notes', ciphertext: Buffer.from('secret-note-plaintext').toString('base64') });
    const push1 = await signedCall(env, '/sync/push', { records: [r1, r2] }, acc.device);
    assert.equal(push1.status, 200, push1.text);
    assert.equal(push1.json.accepted, 2);
    assert.deepEqual(push1.json.conflicts, []);

    // Máy chủ chỉ lưu trữ bản mã, không thấy dữ liệu gốc
    const rows = env.DB.db.prepare('SELECT * FROM records ORDER BY seq').all();
    assert.equal(rows.length, 2);
    assert.equal(rows[0].ciphertext, r1.ciphertext);
    assert.equal(rows[0].deleted, 0);
    assert.ok(!JSON.stringify(rows).includes('secret-note-plaintext'));

    // Đẩy lại cùng phiên bản → xung đột, trả bản ghi hiện có
    const pushDup = await signedCall(env, '/sync/push', { records: [r1] }, acc.device);
    assert.equal(pushDup.json.accepted, 0);
    assert.equal(pushDup.json.conflicts.length, 1);
    assert.equal(pushDup.json.conflicts[0].id, 'e1');
    assert.equal(pushDup.json.conflicts[0].version, 1);

    // Phiên bản cao hơn được chấp nhận và xóa mềm thành tombstone
    const r1v2 = record({ id: 'e1', version: 2, deleted: true });
    const pushV2 = await signedCall(env, '/sync/push', { records: [r1v2] }, acc.device);
    assert.equal(pushV2.json.accepted, 1);
    assert.deepEqual(pushV2.json.conflicts, []);
    const rowE1 = env.DB.db.prepare("SELECT * FROM records WHERE id = 'e1'").get();
    assert.equal(rowE1.version, 2);
    assert.equal(rowE1.deleted, 1);
    assert.equal(rowE1.ciphertext, r1v2.ciphertext);

    // Pull từ đầu: thứ tự theo seq tăng dần, bản ghi mới nhất cuối cùng
    const pullAll = await signedCall(env, '/sync/pull', { since: 0 }, acc.device);
    assert.equal(pullAll.status, 200);
    assert.equal(pullAll.json.records.length, 2);
    assert.equal(pullAll.json.records[0].id, 'e2');
    assert.equal(pullAll.json.records[1].id, 'e1');
    assert.equal(pullAll.json.records[1].version, 2);
    assert.equal(pullAll.json.records[1].deleted, true);
    assert.equal(pullAll.json.hasMore, false);
    const cursor = pullAll.json.nextSince;
    assert.ok(cursor > 0);

    // Không có gì mới kể từ cursor
    const pullNone = await signedCall(env, '/sync/pull', { since: cursor }, acc.device);
    assert.deepEqual(pullNone.json.records, []);
    assert.equal(pullNone.json.nextSince, cursor);

    // Bản ghi bị cập nhật nhận seq mới nên pull theo cursor cũ vẫn thấy
    const r2v2 = record({ id: 'e2', version: 2, collection: 'notes' });
    await signedCall(env, '/sync/push', { records: [r2v2] }, acc.device);
    const pullDelta = await signedCall(env, '/sync/pull', { since: cursor }, acc.device);
    assert.equal(pullDelta.json.records.length, 1);
    assert.equal(pullDelta.json.records[0].id, 'e2');
    assert.equal(pullDelta.json.records[0].version, 2);
    assert.ok(pullDelta.json.nextSince > cursor);
  });

  test('Phân trang pull tối đa 200 bản ghi mỗi lần', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    for (let batch = 0; batch < 2; batch++) {
      const records = [];
      for (let i = 0; i < 150; i++) {
        records.push(record({ id: `e${batch * 150 + i}`, version: 1 }));
      }
      const push = await signedCall(env, '/sync/push', { records }, acc.device);
      assert.equal(push.status, 200, push.text);
      assert.equal(push.json.accepted, 150);
    }
    const page1 = await signedCall(env, '/sync/pull', { since: 0 }, acc.device);
    assert.equal(page1.json.records.length, 200);
    assert.equal(page1.json.hasMore, true);
    const page2 = await signedCall(env, '/sync/pull', { since: page1.json.nextSince }, acc.device);
    assert.equal(page2.json.records.length, 100);
    assert.equal(page2.json.hasMore, false);
    const ids = new Set([...page1.json.records, ...page2.json.records].map((r) => r.id));
    assert.equal(ids.size, 300);
  });

  test('Kiểm tra dữ liệu đẩy vào và tài khoản tách biệt', async () => {
    const env = newEnv();
    const accA = await registerAccount(env, 'A');
    const accB = await registerAccount(env, 'B');
    await signedCall(env, '/sync/push', { records: [record({ id: 'shared-id', version: 3 })] }, accA.device);

    // Tài khoản B không thấy dữ liệu của A
    const pullB = await signedCall(env, '/sync/pull', { since: 0 }, accB.device);
    assert.deepEqual(pullB.json.records, []);
    // B có thể dùng cùng id với phiên bản thấp hơn mà không xung đột
    const pushB = await signedCall(env, '/sync/push', { records: [record({ id: 'shared-id', version: 1 })] }, accB.device);
    assert.equal(pushB.json.accepted, 1);
    assert.deepEqual(pushB.json.conflicts, []);
    // B không thu hồi được thiết bị của A
    const revokeCross = await signedCall(env, '/sync/revoke', { deviceId: accA.device.id }, accB.device);
    assert.equal(revokeCross.status, 404);

    // Dữ liệu sai
    const badCollection = await signedCall(env, '/sync/push', { records: [record({ collection: 'passwords' })] }, accA.device);
    assert.equal(badCollection.status, 400);
    const badVersion = await signedCall(env, '/sync/push', { records: [record({ version: 0 })] }, accA.device);
    assert.equal(badVersion.status, 400);
    const badDeleted = await signedCall(env, '/sync/push', { records: [record({ deleted: 'yes' })] }, accA.device);
    assert.equal(badDeleted.status, 400);
    const missing = await signedCall(env, '/sync/push', {}, accA.device);
    assert.equal(missing.status, 400);
    const dupInBatch = await signedCall(env, '/sync/push', { records: [record({ id: 'x' }), record({ id: 'x', version: 2 })] }, accA.device);
    assert.equal(dupInBatch.status, 400);
    const tooMany = await signedCall(
      env,
      '/sync/push',
      { records: Array.from({ length: 201 }, (_, i) => record({ id: `m${i}` })) },
      accA.device,
    );
    assert.equal(tooMany.status, 413);
    const badSince = await signedCall(env, '/sync/pull', { since: -1 }, accA.device);
    assert.equal(badSince.status, 400);
  });
});

describe('thu hồi và khôi phục', () => {
  test('Thu hồi thiết bị: thiết bị bị thu hồi mất quyền truy cập, không tự thu hồi mình', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const { device: deviceB } = await linkNewDevice(env, acc, 'Máy B');
    assert.equal((await signedCall(env, '/sync/pull', { since: 0 }, deviceB)).status, 200);

    const revoke = await signedCall(env, '/sync/revoke', { deviceId: deviceB.id }, acc.device);
    assert.equal(revoke.status, 200, revoke.text);
    const afterRevoke = await signedCall(env, '/sync/pull', { since: 0 }, deviceB);
    assert.equal(afterRevoke.status, 401);
    assert.equal(afterRevoke.json.error.code, 'device_revoked');
    // Thiết bị A vẫn hoạt động
    assert.equal((await signedCall(env, '/sync/pull', { since: 0 }, acc.device)).status, 200);
    // Không tự thu hồi chính mình
    const self = await signedCall(env, '/sync/revoke', { deviceId: acc.device.id }, acc.device);
    assert.equal(self.status, 400);
    // Thiết bị không tồn tại
    const missing = await signedCall(env, '/sync/revoke', { deviceId: 'dev_nope' }, acc.device);
    assert.equal(missing.status, 404);
  });

  test('Khôi phục bằng mã khôi phục: sai bị từ chối, đúng tạo thiết bị mới và trả gói khóa', async () => {
    const env = newEnv();
    const acc = await registerAccount(env);
    const identity = newIdentity();
    const base = {
      accountId: acc.accountId,
      deviceName: 'Máy C',
      encryptionPublicKey: randomBytes(32).toString('base64'),
      signingPublicKey: identity.publicKeyB64,
    };
    const wrong = await call(env, 'POST', '/sync/recovery', {
      ...base,
      recoveryVerifier: randomBytes(32).toString('hex'),
    });
    assert.equal(wrong.status, 403);
    assert.equal(wrong.json.error.code, 'bad_recovery');
    const unknown = await call(env, 'POST', '/sync/recovery', {
      ...base,
      accountId: randomBytes(16).toString('hex'),
      recoveryVerifier: acc.recoveryVerifier,
    });
    assert.equal(unknown.status, 403);

    const ok = await call(env, 'POST', '/sync/recovery', {
      ...base,
      recoveryVerifier: acc.recoveryVerifier,
    });
    assert.equal(ok.status, 200, ok.text);
    assert.equal(ok.json.accountId, acc.accountId);
    assert.deepEqual(ok.json.recoveryWrap, acc.recoveryWrap);
    const deviceC = { id: ok.json.deviceId, token: ok.json.deviceToken, privateKey: identity.privateKey };
    assert.equal((await signedCall(env, '/sync/pull', { since: 0 }, deviceC)).status, 200);
    // Thiết bị khôi phục cũng đẩy được dữ liệu vào cùng tài khoản
    const push = await signedCall(env, '/sync/push', { records: [record({ id: 'restored' })] }, deviceC);
    assert.equal(push.json.accepted, 1);
    const pullA = await signedCall(env, '/sync/pull', { since: 0 }, acc.device);
    assert.equal(pullA.json.records.length, 1);
    assert.equal(pullA.json.records[0].id, 'restored');
  });
});
