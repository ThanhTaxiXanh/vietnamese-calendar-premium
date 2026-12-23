/**
 * Lịch Việt Nam Premium - E2EE sync Worker (Cloudflare Workers + D1).
 *
 * Zero-knowledge design: the Worker stores and returns encrypted envelopes.
 * It validates:
 *   - bearer token (only a SHA-256 hash of the token is stored),
 *   - Ed25519 request signatures over:
 *       POST\n/v1<path>\n<timestamp>\n<nonce>\n<sha256 hex of raw body>
 *   - timestamp freshness (+/- 300 s) and single-use nonces,
 *   - record versions (last-writer-wins by version, conflicts returned),
 *   - link code expiry and single use.
 *
 * Routes (all POST unless noted):
 *   GET  /v1/health
 *   POST /v1/sync/register
 *   POST /v1/sync/device/link   (actions: begin, join, inspect, complete, claim)
 *   POST /v1/sync/push
 *   POST /v1/sync/pull
 *   POST /v1/sync/recovery
 *   POST /v1/sync/revoke
 */

const API_PREFIX = '/v1';
const MAX_BODY_BYTES = 512 * 1024;
const MAX_RECORDS_PER_PUSH = 200;
const MAX_PULL_RECORDS = 200;
const MAX_CIPHERTEXT_B64 = 128 * 1024;
const ALLOWED_COLLECTIONS = new Set(['personal_events', 'notes']);
const CLOCK_SKEW_SECONDS = 300;
const NONCE_RETENTION_SECONDS = 600;
const DEFAULT_LINK_TTL_SECONDS = 600;
const MAX_LINK_TTL_SECONDS = 1800;

const encoder = new TextEncoder();

class ApiError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

// ------------------------------------------------------------------ helpers

function jsonResponse(body, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
      'referrer-policy': 'no-referrer',
      ...extraHeaders,
    },
  });
}

function errorResponse(status, code, message) {
  return jsonResponse({ error: { code, message } }, status);
}

function bytesToHex(bytes) {
  let out = '';
  for (let i = 0; i < bytes.length; i++) out += bytes[i].toString(16).padStart(2, '0');
  return out;
}

function bytesToB64(bytes) {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) binary += String.fromCharCode(bytes[i]);
  return btoa(binary);
}

function b64ToBytes(b64) {
  const binary = atob(b64);
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) out[i] = binary.charCodeAt(i);
  return out;
}

function randomBytes(length) {
  const out = new Uint8Array(length);
  crypto.getRandomValues(out);
  return out;
}

function randomHex(byteLength) {
  return bytesToHex(randomBytes(byteLength));
}

async function sha256Hex(data) {
  const bytes = typeof data === 'string' ? encoder.encode(data) : data;
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return bytesToHex(new Uint8Array(digest));
}

function timingSafeEqualHex(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

function isHex(value, length) {
  return typeof value === 'string' && value.length === length && /^[0-9a-f]+$/.test(value);
}

function isBase64Bytes(value, byteLength) {
  if (typeof value !== 'string' || value.length > 1024) return false;
  try {
    return b64ToBytes(value).length === byteLength;
  } catch {
    return false;
  }
}

function isNonEmptyString(value, maxLength) {
  return typeof value === 'string' && value.length > 0 && value.length <= maxLength;
}

function nowSeconds() {
  return Math.floor(Date.now() / 1000);
}

async function readJsonBody(request) {
  const raw = await request.text();
  if (encoder.encode(raw).length > MAX_BODY_BYTES) {
    throw new ApiError(413, 'payload_too_large', 'Nội dung yêu cầu quá lớn');
  }
  if (raw.trim() === '') return { raw, body: {} };
  let parsed;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new ApiError(400, 'bad_json', 'JSON không hợp lệ');
  }
  if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new ApiError(400, 'bad_json', 'JSON phải là đối tượng');
  }
  return { raw, body: parsed };
}

async function verifyEd25519(publicKeyB64, signatureB64, message) {
  try {
    const key = await crypto.subtle.importKey(
      'raw',
      b64ToBytes(publicKeyB64),
      { name: 'Ed25519' },
      false,
      ['verify'],
    );
    return await crypto.subtle.verify(
      { name: 'Ed25519' },
      key,
      b64ToBytes(signatureB64),
      encoder.encode(message),
    );
  } catch {
    return false;
  }
}

const CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function randomLinkCode() {
  const bytes = randomBytes(8);
  let code = '';
  for (let i = 0; i < 8; i++) code += CODE_ALPHABET[bytes[i] % CODE_ALPHABET.length];
  return code;
}

function normalizeCode(code) {
  return typeof code === 'string' ? code.trim().toUpperCase() : '';
}

// ------------------------------------------------------------- db helpers

async function dbFirst(env, sql, params) {
  return env.DB.prepare(sql).bind(...params).first();
}

async function dbAll(env, sql, params) {
  const result = await env.DB.prepare(sql).bind(...params).all();
  return result.results || [];
}

async function dbRun(env, sql, params) {
  return env.DB.prepare(sql).bind(...params).run();
}

/** Validates the signed request and returns the device row. */
async function authenticate(request, env, path, rawBody) {
  const authHeader = request.headers.get('authorization') || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  const deviceId = request.headers.get('x-device-id') || '';
  const timestampRaw = request.headers.get('x-timestamp') || '';
  const nonce = request.headers.get('x-nonce') || '';
  const signature = request.headers.get('x-signature') || '';
  if (!token || !deviceId || !timestampRaw || !nonce || !signature) {
    throw new ApiError(401, 'unauthorized', 'Thiếu thông tin xác thực');
  }
  const timestamp = Number.parseInt(timestampRaw, 10);
  const now = nowSeconds();
  if (!Number.isFinite(timestamp) || Math.abs(now - timestamp) > CLOCK_SKEW_SECONDS) {
    throw new ApiError(401, 'stale_timestamp', 'Yêu cầu đã hết hạn hoặc đồng hồ thiết bị sai');
  }
  if (!/^[0-9a-f]{16,64}$/.test(nonce)) {
    throw new ApiError(401, 'bad_nonce', 'Nonce không hợp lệ');
  }
  if (nonce.length > 64) throw new ApiError(401, 'bad_nonce', 'Nonce không hợp lệ');

  const device = await dbFirst(env, 'SELECT * FROM devices WHERE id = ?', [deviceId]);
  if (!device) throw new ApiError(401, 'unauthorized', 'Thiết bị không tồn tại');
  const tokenHash = await sha256Hex(token);
  if (!timingSafeEqualHex(tokenHash, device.token_hash)) {
    throw new ApiError(401, 'unauthorized', 'Mã truy cập không đúng');
  }
  if (device.status !== 'active') {
    throw new ApiError(401, 'device_revoked', 'Thiết bị đã bị thu hồi');
  }

  const bodyHash = await sha256Hex(rawBody);
  const canonical = `POST\n${API_PREFIX}${path}\n${timestampRaw}\n${nonce}\n${bodyHash}`;
  const valid = await verifyEd25519(device.signing_public_key, signature, canonical);
  if (!valid) throw new ApiError(401, 'bad_signature', 'Chữ ký yêu cầu không hợp lệ');

  // Single-use nonce: the primary key makes the insert fail on replay.
  try {
    await dbRun(env, 'INSERT INTO nonces (nonce, device_id, created_at) VALUES (?, ?, ?)', [
      nonce,
      deviceId,
      now,
    ]);
  } catch {
    throw new ApiError(401, 'replayed_nonce', 'Yêu cầu đã được sử dụng');
  }
  // Opportunistic cleanup of expired nonces.
  await dbRun(env, 'DELETE FROM nonces WHERE created_at < ?', [now - NONCE_RETENTION_SECONDS]);
  // Best-effort last-seen update.
  await dbRun(env, 'UPDATE devices SET last_seen_at = ? WHERE id = ?', [now, deviceId]);
  return device;
}

async function createDevice(env, accountId, name, encryptionPublicKey, signingPublicKey) {
  const id = `dev_${randomHex(12)}`;
  const token = randomHex(32);
  const tokenHash = await sha256Hex(token);
  const now = nowSeconds();
  await dbRun(
    env,
    `INSERT INTO devices (id, account_id, name, encryption_public_key, signing_public_key, token_hash, status, created_at, last_seen_at)
     VALUES (?, ?, ?, ?, ?, ?, 'active', ?, ?)`,
    [id, accountId, (name || '').slice(0, 100), encryptionPublicKey, signingPublicKey, tokenHash, now, now],
  );
  return { id, token };
}

// ---------------------------------------------------------------- handlers

async function handleHealth(env) {
  let db = 'ok';
  try {
    await dbFirst(env, 'SELECT 1 AS ok', []);
  } catch {
    db = 'error';
  }
  return jsonResponse({
    status: db === 'ok' ? 'ok' : 'degraded',
    service: 'lich-viet-sync',
    apiVersion: API_PREFIX.slice(1),
    db,
    time: nowSeconds(),
  });
}

async function handleRegister(env, body) {
  const { accountId, deviceName, encryptionPublicKey, signingPublicKey, recoveryVerifier, recoveryWrap } = body;
  if (!isHex(accountId, 32)) throw new ApiError(400, 'bad_request', 'accountId không hợp lệ');
  if (!isBase64Bytes(encryptionPublicKey, 32) || !isBase64Bytes(signingPublicKey, 32)) {
    throw new ApiError(400, 'bad_request', 'Khóa công khai không hợp lệ');
  }
  if (!isHex(recoveryVerifier, 64)) throw new ApiError(400, 'bad_request', 'recoveryVerifier không hợp lệ');
  if (
    !recoveryWrap ||
    typeof recoveryWrap !== 'object' ||
    typeof recoveryWrap.nonce !== 'string' ||
    typeof recoveryWrap.cipherText !== 'string' ||
    typeof recoveryWrap.mac !== 'string' ||
    recoveryWrap.cipherText.length > 4096
  ) {
    throw new ApiError(400, 'bad_request', 'recoveryWrap không hợp lệ');
  }
  const existing = await dbFirst(env, 'SELECT account_id FROM accounts WHERE account_id = ?', [accountId]);
  if (existing) throw new ApiError(409, 'account_exists', 'Tài khoản đồng bộ đã tồn tại');
  await dbRun(
    env,
    'INSERT INTO accounts (account_id, recovery_verifier, recovery_wrap, created_at) VALUES (?, ?, ?, ?)',
    [accountId, recoveryVerifier, JSON.stringify(recoveryWrap), nowSeconds()],
  );
  const device = await createDevice(env, accountId, deviceName, encryptionPublicKey, signingPublicKey);
  return jsonResponse({ accountId, deviceId: device.id, deviceToken: device.token, apiVersion: API_PREFIX.slice(1) });
}

async function handleLink(env, body, device) {
  const action = body.action;
  const now = nowSeconds();
  switch (action) {
    case 'begin': {
      const ttlRaw = Number.parseInt(String(body.ttlSeconds ?? DEFAULT_LINK_TTL_SECONDS), 10);
      const ttl = Number.isFinite(ttlRaw) ? Math.min(Math.max(ttlRaw, 60), MAX_LINK_TTL_SECONDS) : DEFAULT_LINK_TTL_SECONDS;
      const expiresAt = now + ttl;
      // Retire expired link codes for this account.
      await dbRun(env, 'DELETE FROM link_codes WHERE expires_at < ?', [now - 3600]);
      let code = randomLinkCode();
      for (let attempt = 0; attempt < 5; attempt++) {
        const clash = await dbFirst(env, 'SELECT code FROM link_codes WHERE code = ?', [code]);
        if (!clash) break;
        code = randomLinkCode();
      }
      await dbRun(
        env,
        `INSERT INTO link_codes (code, account_id, creator_device_id, expires_at, created_at)
         VALUES (?, ?, ?, ?, ?)`,
        [code, device.account_id, device.id, expiresAt, now],
      );
      return jsonResponse({ code, expiresAt: expiresAt * 1000 });
    }
    case 'join': {
      const code = normalizeCode(body.code);
      if (!/^[A-Z0-9]{8}$/.test(code)) throw new ApiError(400, 'bad_code', 'Mã liên kết không hợp lệ');
      if (!isBase64Bytes(body.encryptionPublicKey, 32) || !isBase64Bytes(body.signingPublicKey, 32)) {
        throw new ApiError(400, 'bad_request', 'Khóa công khai không hợp lệ');
      }
      const link = await dbFirst(env, 'SELECT * FROM link_codes WHERE code = ?', [code]);
      if (!link) throw new ApiError(404, 'link_not_found', 'Mã liên kết không tồn tại');
      if (link.wrapped_key || link.claimed_device_id) {
        throw new ApiError(409, 'link_consumed', 'Mã liên kết đã được sử dụng');
      }
      if (link.expires_at < now) throw new ApiError(410, 'link_expired', 'Mã liên kết đã hết hạn');
      const pending = JSON.stringify({
        deviceName: typeof body.deviceName === 'string' ? body.deviceName.slice(0, 100) : '',
        encryptionPublicKey: body.encryptionPublicKey,
        signingPublicKey: body.signingPublicKey,
      });
      await dbRun(env, 'UPDATE link_codes SET pending_device = ? WHERE code = ?', [pending, code]);
      return jsonResponse({ status: 'waiting', expiresAt: link.expires_at * 1000 });
    }
    case 'inspect': {
      const code = normalizeCode(body.code);
      const link = await dbFirst(env, 'SELECT * FROM link_codes WHERE code = ? AND account_id = ?', [code, device.account_id]);
      if (!link) throw new ApiError(404, 'link_not_found', 'Mã liên kết không tồn tại');
      return jsonResponse({
        status: link.wrapped_key ? 'ready' : 'waiting',
        expiresAt: link.expires_at * 1000,
        pendingDevice: link.pending_device ? JSON.parse(link.pending_device) : null,
      });
    }
    case 'complete': {
      const code = normalizeCode(body.code);
      const link = await dbFirst(env, 'SELECT * FROM link_codes WHERE code = ? AND account_id = ?', [code, device.account_id]);
      if (!link) throw new ApiError(404, 'link_not_found', 'Mã liên kết không tồn tại');
      if (link.expires_at < now) throw new ApiError(410, 'link_expired', 'Mã liên kết đã hết hạn');
      if (!link.pending_device) throw new ApiError(409, 'no_pending_device', 'Chưa có thiết bị nào tham gia mã này');
      if (link.wrapped_key) throw new ApiError(409, 'link_consumed', 'Mã liên kết đã được hoàn tất');
      const aad = body.aad;
      const wrapped = body.wrappedKey;
      if (aad !== `device-link:${device.account_id}:${code}`) {
        throw new ApiError(400, 'bad_request', 'AAD không khớp với mã liên kết');
      }
      if (!wrapped || typeof wrapped !== 'object' || typeof wrapped.nonce !== 'string' || typeof wrapped.cipherText !== 'string' || typeof wrapped.mac !== 'string' || wrapped.cipherText.length > 4096) {
        throw new ApiError(400, 'bad_request', 'wrappedKey không hợp lệ');
      }
      await dbRun(env, 'UPDATE link_codes SET wrapped_key = ? WHERE code = ?', [JSON.stringify({ aad, keyEnvelope: wrapped }), code]);
      return jsonResponse({ status: 'ready' });
    }
    case 'claim': {
      const code = normalizeCode(body.code);
      if (!/^[A-Z0-9]{8}$/.test(code)) throw new ApiError(400, 'bad_code', 'Mã liên kết không hợp lệ');
      const link = await dbFirst(env, 'SELECT * FROM link_codes WHERE code = ?', [code]);
      if (!link) throw new ApiError(404, 'link_not_found', 'Mã liên kết không tồn tại');
      if (link.claimed_device_id) throw new ApiError(409, 'link_consumed', 'Mã liên kết đã được sử dụng');
      if (link.expires_at < now) throw new ApiError(410, 'link_expired', 'Mã liên kết đã hết hạn');
      if (!link.wrapped_key || !link.pending_device) {
        return jsonResponse({ status: 'waiting', expiresAt: link.expires_at * 1000 });
      }
      const pending = JSON.parse(link.pending_device);
      const claimedName = typeof body.deviceName === 'string' && body.deviceName.trim() ? body.deviceName : pending.deviceName;
      const newDevice = await createDevice(
        env,
        link.account_id,
        claimedName,
        pending.encryptionPublicKey,
        pending.signingPublicKey,
      );
      await dbRun(env, 'UPDATE link_codes SET claimed_device_id = ? WHERE code = ?', [newDevice.id, code]);
      return jsonResponse({
        status: 'linked',
        accountId: link.account_id,
        deviceId: newDevice.id,
        deviceToken: newDevice.token,
        wrappedKey: JSON.parse(link.wrapped_key),
      });
    }
    default:
      throw new ApiError(400, 'bad_action', 'Hành động liên kết không hợp lệ');
  }
}

function publicRecord(row) {
  return {
    collection: row.collection,
    id: row.id,
    version: row.version,
    deleted: !!row.deleted,
    ciphertext: row.ciphertext,
    nonce: row.nonce,
    mac: row.mac,
    updatedAt: row.updated_at,
  };
}

function validateIncomingRecord(record) {
  if (!record || typeof record !== 'object') throw new ApiError(400, 'bad_record', 'Bản ghi không hợp lệ');
  const { collection, id, version, deleted, ciphertext, nonce, mac, updatedAt } = record;
  if (!ALLOWED_COLLECTIONS.has(collection)) throw new ApiError(400, 'bad_record', 'collection không hợp lệ');
  if (!isNonEmptyString(id, 128)) throw new ApiError(400, 'bad_record', 'id không hợp lệ');
  if (!Number.isInteger(version) || version < 1 || version > 1e9) throw new ApiError(400, 'bad_record', 'version không hợp lệ');
  if (typeof deleted !== 'boolean') throw new ApiError(400, 'bad_record', 'deleted không hợp lệ');
  if (typeof ciphertext !== 'string' || ciphertext.length === 0 || ciphertext.length > MAX_CIPHERTEXT_B64) {
    throw new ApiError(400, 'bad_record', 'ciphertext không hợp lệ');
  }
  if (typeof nonce !== 'string' || nonce.length > 128) throw new ApiError(400, 'bad_record', 'nonce không hợp lệ');
  if (typeof mac !== 'string' || mac.length > 128) throw new ApiError(400, 'bad_record', 'mac không hợp lệ');
  if (!Number.isInteger(updatedAt) || updatedAt < 0) throw new ApiError(400, 'bad_record', 'updatedAt không hợp lệ');
}

async function handlePush(env, body, device) {
  const records = body.records;
  if (!Array.isArray(records) || records.length === 0) throw new ApiError(400, 'bad_request', 'Thiếu danh sách bản ghi');
  if (records.length > MAX_RECORDS_PER_PUSH) throw new ApiError(413, 'too_many_records', 'Quá nhiều bản ghi trong một lần đẩy');
  const accountId = device.account_id;
  let accepted = 0;
  const conflicts = [];
  let seqRow = await dbFirst(env, 'SELECT COALESCE(MAX(seq), 0) AS max_seq FROM records', []);
  let seq = Number(seqRow ? seqRow.max_seq : 0);
  const seen = new Set();
  for (const record of records) {
    validateIncomingRecord(record);
    const key = `${record.collection}|${record.id}`;
    if (seen.has(key)) throw new ApiError(400, 'duplicate_record', 'Bản ghi bị trùng trong cùng yêu cầu');
    seen.add(key);
    const existing = await dbFirst(
      env,
      'SELECT * FROM records WHERE account_id = ? AND collection = ? AND id = ?',
      [accountId, record.collection, record.id],
    );
    if (existing) {
      if (record.version <= existing.version) {
        conflicts.push(publicRecord(existing));
        continue;
      }
    }
    seq += 1;
    await dbRun(
      env,
      `INSERT INTO records (account_id, collection, id, version, deleted, ciphertext, nonce, mac, updated_at, seq)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT (account_id, collection, id) DO UPDATE SET
         version = excluded.version,
         deleted = excluded.deleted,
         ciphertext = excluded.ciphertext,
         nonce = excluded.nonce,
         mac = excluded.mac,
         updated_at = excluded.updated_at,
         seq = excluded.seq`,
      [
        accountId,
        record.collection,
        record.id,
        record.version,
        record.deleted ? 1 : 0,
        record.ciphertext,
        record.nonce,
        record.mac,
        record.updatedAt,
        seq,
      ],
    );
    accepted += 1;
  }
  return jsonResponse({ accepted, conflicts, serverTime: Date.now() });
}

async function handlePull(env, body, device) {
  const rawSince = body.since;
  const since = rawSince === undefined || rawSince === null ? 0 : rawSince;
  if (!Number.isInteger(since) || since < 0) throw new ApiError(400, 'bad_request', 'since không hợp lệ');
  const rows = await dbAll(
    env,
    `SELECT * FROM records WHERE account_id = ? AND seq > ? ORDER BY seq ASC LIMIT ?`,
    [device.account_id, since, MAX_PULL_RECORDS + 1],
  );
  const hasMore = rows.length > MAX_PULL_RECORDS;
  const page = hasMore ? rows.slice(0, MAX_PULL_RECORDS) : rows;
  const nextSince = page.length > 0 ? page[page.length - 1].seq : since;
  return jsonResponse({
    records: page.map(publicRecord),
    nextSince,
    hasMore,
    serverTime: Date.now(),
  });
}

async function handleRevoke(env, body, device) {
  const targetId = body.deviceId;
  if (!isNonEmptyString(targetId, 128)) throw new ApiError(400, 'bad_request', 'Thiếu mã thiết bị');
  if (targetId === device.id) {
    throw new ApiError(400, 'cannot_revoke_self', 'Không thể thu hồi chính thiết bị đang dùng');
  }
  const target = await dbFirst(env, 'SELECT * FROM devices WHERE id = ? AND account_id = ?', [targetId, device.account_id]);
  if (!target) throw new ApiError(404, 'device_not_found', 'Không tìm thấy thiết bị');
  if (target.status !== 'revoked') {
    await dbRun(env, 'UPDATE devices SET status = ?, revoked_at = ? WHERE id = ?', ['revoked', nowSeconds(), targetId]);
  }
  return jsonResponse({ revoked: true, deviceId: targetId });
}

async function handleRecovery(env, body) {
  const { accountId, recoveryVerifier, deviceName, encryptionPublicKey, signingPublicKey } = body;
  if (!isHex(accountId, 32) || !isHex(recoveryVerifier, 64)) {
    throw new ApiError(400, 'bad_request', 'Thông tin khôi phục không hợp lệ');
  }
  if (!isBase64Bytes(encryptionPublicKey, 32) || !isBase64Bytes(signingPublicKey, 32)) {
    throw new ApiError(400, 'bad_request', 'Khóa công khai không hợp lệ');
  }
  const account = await dbFirst(env, 'SELECT * FROM accounts WHERE account_id = ?', [accountId]);
  // The verifier is derived from the recovery key and account id; a wrong
  // recovery key is rejected before any device is created.
  if (!account || !timingSafeEqualHex(account.recovery_verifier, recoveryVerifier)) {
    throw new ApiError(403, 'bad_recovery', 'Mã khôi phục không đúng');
  }
  const device = await createDevice(env, accountId, deviceName, encryptionPublicKey, signingPublicKey);
  return jsonResponse({
    accountId,
    deviceId: device.id,
    deviceToken: device.token,
    recoveryWrap: JSON.parse(account.recovery_wrap),
  });
}

// ------------------------------------------------------------------ router

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const corsHeaders = {};
    const allowedOrigin = env && env.ALLOWED_ORIGIN;
    if (allowedOrigin && request.headers.get('origin') === allowedOrigin) {
      corsHeaders['access-control-allow-origin'] = allowedOrigin;
      corsHeaders['access-control-allow-headers'] = 'content-type, authorization, x-device-id, x-timestamp, x-nonce, x-signature';
      corsHeaders['access-control-allow-methods'] = 'GET, POST, OPTIONS';
    }
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders });
    }
    const withCors = (response) => {
      for (const [k, v] of Object.entries(corsHeaders)) response.headers.set(k, v);
      return response;
    };
    try {
      if (!url.pathname.startsWith(API_PREFIX + '/')) {
        throw new ApiError(404, 'not_found', 'Không tìm thấy đường dẫn');
      }
      const path = url.pathname.slice(API_PREFIX.length);
      if (path === '/health') {
        if (request.method !== 'GET') throw new ApiError(405, 'method_not_allowed', 'Chỉ hỗ trợ GET');
        return withCors(await handleHealth(env));
      }
      if (request.method !== 'POST') throw new ApiError(405, 'method_not_allowed', 'Chỉ hỗ trợ POST');
      const { raw, body } = await readJsonBody(request);
      switch (path) {
        case '/sync/register':
          return withCors(await handleRegister(env, body));
        case '/sync/device/link': {
          const action = body.action;
          if (action === 'join' || action === 'claim') return withCors(await handleLink(env, body, null));
          const device = await authenticate(request, env, path, raw);
          return withCors(await handleLink(env, body, device));
        }
        case '/sync/recovery':
          return withCors(await handleRecovery(env, body));
        case '/sync/push': {
          const device = await authenticate(request, env, path, raw);
          return withCors(await handlePush(env, body, device));
        }
        case '/sync/pull': {
          const device = await authenticate(request, env, path, raw);
          return withCors(await handlePull(env, body, device));
        }
        case '/sync/revoke': {
          const device = await authenticate(request, env, path, raw);
          return withCors(await handleRevoke(env, body, device));
        }
        default:
          throw new ApiError(404, 'not_found', 'Không tìm thấy đường dẫn');
      }
    } catch (error) {
      if (error instanceof ApiError) {
        return withCors(errorResponse(error.status, error.code, error.message));
      }
      // Do not leak internal details.
      return withCors(errorResponse(500, 'internal_error', 'Lỗi máy chủ'));
    }
  },
};
