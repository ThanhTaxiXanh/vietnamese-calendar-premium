# Backend đồng bộ (Cloudflare Worker + D1)

Worker này là backend **mã hóa đầu cuối** cho Lịch Việt Nam Premium. Nó chỉ lưu trữ bản mã và xác thực yêu cầu; không thể đọc dữ liệu người dùng. Chi tiết bảo mật: [../docs/security.md](../docs/security.md).

## Cấu trúc

```
backend/
  worker/
    src/index.js            # Worker (fetch handler, không phụ thuộc gói ngoài)
    wrangler.toml           # cấu hình triển khai (dán database_id D1 của bạn)
    migrations/0001_init.sql
    package.json
  tests/
    d1.mjs                  # adapter D1 mô phỏng bằng node:sqlite
    worker.test.mjs         # 12 nhóm kiểm thử
```

## Chạy kiểm thử

Yêu cầu Node ≥ 22.5 (dùng mô-đun có sẵn `node:sqlite`), không cần cài `npm install`:

```bash
cd backend
node --test tests/worker.test.mjs
```

## Triển khai

```bash
cd backend/worker
npx wrangler login
npx wrangler d1 create lich-viet-sync
# dán database_id vào wrangler.toml
npx wrangler d1 execute lich-viet-sync --remote --file=migrations/0001_init.sql
npx wrangler deploy
curl https://<worker>.workers.dev/v1/health
```

Sau đó dựng ứng dụng với `--dart-define=SYNC_BASE_URL=https://<worker>.workers.dev` hoặc nhập địa chỉ này trong **Cài đặt → Đồng bộ → Địa chỉ máy chủ**.

Gói miễn phí Cloudflare Workers + D1 đủ cho sử dụng cá nhân/nhóm nhỏ (giới hạn hạn mức của Cloudflare có thể thay đổi; không có bảo đảm SLA).

## Giao thức (phiên bản `/v1`)

Mọi yêu cầu (trừ `GET /v1/health`) là `POST` với JSON. Yêu cầu cần xác thực gồm các header:

| Header | Ý nghĩa |
| --- | --- |
| `Authorization` | `Bearer <deviceToken>` |
| `X-Device-Id` | mã thiết bị do máy chủ cấp |
| `X-Timestamp` | giây Unix, lệch tối đa 300 giây |
| `X-Nonce` | hex 16–64 ký tự, dùng một lần |
| `X-Signature` | Ed25519 base64 trên `POST\n/v1<path>\n<timestamp>\n<nonce>\n<sha256_hex(body)>` |

### Điểm cuối

| Đường dẫn | Xác thực | Nội dung |
| --- | --- | --- |
| `GET /v1/health` | không | `{status, service, apiVersion, db, time}` |
| `POST /v1/sync/register` | không | `{accountId, deviceName, encryptionPublicKey, signingPublicKey, recoveryVerifier, recoveryWrap}` → `{accountId, deviceId, deviceToken}` |
| `POST /v1/sync/device/link` | tùy `action` | `begin` (cần xác thực) → `{code, expiresAt}`; `join` (công khai) `{code, deviceName, encryptionPublicKey, signingPublicKey}`; `inspect` (cần xác thực) `{code}` → `{status, pendingDevice}`; `complete` (cần xác thực) `{code, aad, wrappedKey}`; `claim` (công khai) `{code, deviceName}` → `{status:'linked', accountId, deviceId, deviceToken, wrappedKey}` hoặc `{status:'waiting'}` |
| `POST /v1/sync/push` | có | `{records:[{collection, id, version, deleted, ciphertext, nonce, mac, updatedAt}]}` → `{accepted, conflicts, serverTime}` |
| `POST /v1/sync/pull` | có | `{since}` → `{records, nextSince, hasMore, serverTime}` (tối đa 200 bản ghi/trang) |
| `POST /v1/sync/recovery` | không | `{accountId, recoveryVerifier, deviceName, encryptionPublicKey, signingPublicKey}` → `{accountId, deviceId, deviceToken, recoveryWrap}` |
| `POST /v1/sync/revoke` | có | `{deviceId}` → `{revoked:true}` |

`collection` chỉ chấp nhận `personal_events` và `notes`. Mã lỗi trả về dạng `{ "error": { "code": "...", "message": "..." } }`; các mã chính: `unauthorized`, `device_revoked`, `stale_timestamp`, `replayed_nonce`, `bad_signature`, `link_not_found`, `link_consumed`, `link_expired`, `bad_recovery`, `payload_too_large`.

## Giới hạn

- Chưa có rate-limit riêng trong Worker; nên bật Cloudflare WAF/Rate limiting nếu công khai.
- Không lưu lịch sử phiên bản cũ của bản ghi (chỉ phiên bản mới nhất + số seq).
- Chưa có endpoint xóa tài khoản đồng bộ (có thể xóa trực tiếp bằng D1).
