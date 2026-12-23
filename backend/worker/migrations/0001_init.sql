-- Lịch Việt Nam Premium - E2EE sync backend (Cloudflare D1 / SQLite)
-- The server never receives plaintext personal data: it stores only
-- encrypted record envelopes, device public keys, token hashes and
-- recovery material that is itself encrypted with the user's recovery key.

CREATE TABLE IF NOT EXISTS accounts (
  account_id        TEXT PRIMARY KEY,
  recovery_verifier TEXT NOT NULL,
  recovery_wrap     TEXT NOT NULL,
  created_at        INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS devices (
  id                   TEXT PRIMARY KEY,
  account_id           TEXT NOT NULL,
  name                 TEXT NOT NULL DEFAULT '',
  encryption_public_key TEXT NOT NULL,
  signing_public_key   TEXT NOT NULL,
  token_hash           TEXT NOT NULL,
  status               TEXT NOT NULL DEFAULT 'active',
  created_at           INTEGER NOT NULL,
  last_seen_at         INTEGER,
  revoked_at           INTEGER
);
CREATE INDEX IF NOT EXISTS idx_devices_account ON devices (account_id);
CREATE INDEX IF NOT EXISTS idx_devices_token ON devices (token_hash);

CREATE TABLE IF NOT EXISTS link_codes (
  code              TEXT PRIMARY KEY,
  account_id        TEXT NOT NULL,
  creator_device_id TEXT NOT NULL,
  expires_at        INTEGER NOT NULL,
  pending_device    TEXT,
  wrapped_key       TEXT,
  claimed_device_id TEXT,
  created_at        INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_link_codes_account ON link_codes (account_id);

CREATE TABLE IF NOT EXISTS records (
  account_id TEXT NOT NULL,
  collection TEXT NOT NULL,
  id         TEXT NOT NULL,
  version    INTEGER NOT NULL,
  deleted    INTEGER NOT NULL DEFAULT 0,
  ciphertext TEXT NOT NULL,
  nonce      TEXT NOT NULL,
  mac        TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  seq        INTEGER NOT NULL,
  PRIMARY KEY (account_id, collection, id)
);
CREATE INDEX IF NOT EXISTS idx_records_seq ON records (account_id, seq);

CREATE TABLE IF NOT EXISTS nonces (
  nonce      TEXT PRIMARY KEY,
  device_id  TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_nonces_created ON nonces (created_at);
