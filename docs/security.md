# Bảo mật, quyền riêng tư và đồng bộ E2EE

## Nguyên tắc

1. **Offline-first**: toàn bộ dữ liệu cá nhân nằm trên thiết bị; không có tài khoản đám mây bắt buộc.
2. **Không thu thập**: không email, không số điện thoại, không quảng cáo, không analytics, không SDK bên thứ ba theo dõi.
3. **Mã hóa đầu cuối** khi người dùng chủ động bật đồng bộ.
4. **Ngân sách 0 đồng**: backend chạy trên gói miễn phí Cloudflare Workers + D1; thời tiết dùng Open-Meteo không khóa API.

## Mật mã

| Mục đích | Thuật toán | Ghi chú |
| --- | --- | --- |
| Mã hóa bản ghi & cấu hình | AES-256-GCM | Nonce 12 byte ngẫu nhiên mỗi lần; AAD ràng buộc ngữ cảnh |
| Dẫn xuất khóa từ mã khôi phục | PBKDF2-HMAC-SHA256, salt = `recovery-wrap:<accountId>` | Mã khôi phục 256 bit (base32, 52 ký tự) |
| Dẫn xuất khóa từ mật khẩu sao lưu | PBKDF2-HMAC-SHA256, 210.000 vòng, salt ngẫu nhiên 16 byte | Mật khẩu tối thiểu 8 ký tự |
| Cấp khóa chính cho thiết bị mới | X25519 (ephemeral) + HKDF-SHA256 + AES-256-GCM | Chỉ thiết bị đích giải mã được |
| Chữ ký yêu cầu đồng bộ | Ed25519 | Khóa bí mật trong Keychain/Keystore |
| Sinh số ngẫu nhiên | `Random.secure()` / WebCrypto | |

AAD (Associated Authenticated Data):

- Bản ghi đồng bộ: `record:<accountId>:<collection>:<id>`
- Gói khóa cho thiết bị mới: `device-link:<accountId>:<code>`
- Gói khóa khôi phục: `recovery-wrap:<accountId>`

AAD ngăn việc cắt–ghép hoặc hoán đổi bản mã giữa các bản ghi, tài khoản hay mã liên kết.

## Luồng đồng bộ

1. **Đăng ký** (thiết bị A): sinh `accountId` ngẫu nhiên 128 bit, cặp khóa Ed25519 + X25519, khóa chính AES-256 256 bit và **mã khôi phục** 256 bit. Gửi lên máy chủ: khóa công khai, verifier của mã khôi phục, gói khóa chính đã mã hóa bằng khóa dẫn xuất từ mã khôi phục. Mã khôi phục **không rời khỏi thiết bị**.
2. **Cấp khóa cho thiết bị mới**: A tạo mã liên kết 8 ký tự (hết hạn sau 10 phút, dùng một lần). B gửi khóa công khai của mình theo mã. A xem thiết bị chờ, bọc khóa chính bằng X25519 + HKDF + AES-GCM cho B và hoàn tất. B nhận và giải mã khóa chính trên thiết bị.
3. **Đẩy**: mã hóa từng bản ghi bằng khóa chính; gửi kèm `version`, `deleted`, `updatedAt`. Máy chủ từ chối phiên bản ≤ bản hiện có và trả lại bản ghi để thiết bị xử lý xung đột.
4. **Kéo**: lấy bản ghi theo con trỏ `seq` tăng dần, tối đa 200 bản ghi mỗi trang; giải mã và trộn theo `version`.
5. **Khôi phục**: thiết bị mới gửi verifier của mã khôi phục; máy chủ trả gói khóa khôi phục; thiết bị giải mã để lấy khóa chính. Sai mã → 403.
6. **Thu hồi**: thiết bị A thu hồi thiết bị B; mọi yêu cầu của B bị từ chối (401 `device_revoked`). Lưu ý: B đã từng có khóa chính nên việc thu hồi chỉ chặn truy cập máy chủ; nếu nghi lộ khóa, hãy tạo tài khoản đồng bộ mới.
7. **Xác thực yêu cầu**: `Authorization: Bearer <token>`, `X-Device-Id`, `X-Timestamp`, `X-Nonce`, `X-Signature`. Chữ ký Ed25519 trên chuỗi:
   `POST\n/v1<path>\n<timestamp>\n<nonce>\n<sha256_hex(body)>`.
   Máy chủ kiểm tra lệch giờ ±300 giây, nonce chưa dùng (lưu trong bảng `nonces`, PK chống phát lại), băm token so với `token_hash` đã lưu.

## Backend lưu gì

- `accounts`: `account_id`, `recovery_verifier`, `recovery_wrap` (bản mã), thời điểm tạo.
- `devices`: khóa công khai, **băm SHA-256 của token**, trạng thái, thời gian hoạt động.
- `link_codes`: mã, thiết bị chờ, gói khóa đã mã hóa, hết hạn.
- `records`: `collection`, `id`, `version`, `deleted`, `ciphertext`, `nonce`, `mac`, `updated_at`, `seq`.
- `nonces`: chống phát lại, tự xóa sau 10 phút.

Máy chủ **không** nhận: tiêu đề/nội dung sự kiện, ghi chú, tên người, ngày sinh, khóa chính, mã khôi phục, mật khẩu.

## Giới hạn đã biết (trung thực)

- Metadata (kích thước bản ghi, thời gian, tần suất đồng bộ, địa chỉ IP) vẫn nhìn thấy ở nhà cung cấp hạ tầng.
- Chưa có giới hạn tần suất theo IP ở tầng Worker (Cloudflare có bảo vệ mặc định nhưng không thay thế rate-limit riêng). Khuyến nghị bật WAF/rate-limit nếu triển khai công khai.
- Chưa có xoay khóa chính; muốn "đổi khóa" hiện cần tạo tài khoản đồng bộ mới và đẩy lại dữ liệu.
- Chưa hỗ trợ đa tài khoản đồng bộ trên cùng thiết bị.
- Ghi chú xung đột được lưu cục bộ dưới dạng đã giải mã (cùng mức bảo vệ với dữ liệu ứng dụng).
- Khóa chính nằm trong `flutter_secure_storage`; nếu thiết bị mất mà mã khôi phục không còn, dữ liệu đồng bộ không thể giải mã.

## Triển khai Worker

```bash
cd backend/worker
npm install -g wrangler
wrangler login                              # chỉ chạy trên máy bạn
wrangler d1 create lich-viet-sync           # ghi database_id vào wrangler.toml
wrangler d1 execute lich-viet-sync --remote --file=migrations/0001_init.sql
wrangler deploy
curl https://<worker>.workers.dev/v1/health
```

- Không cần secret nào bắt buộc. `ALLOWED_ORIGIN` chỉ cần nếu có ứng dụng web gọi API.
- Không ghi `database_id`, token hay khóa vào repo công khai.
- Kiểm thử cục bộ bằng Node ≥ 22.5 (dùng `node:sqlite` mô phỏng D1): `cd backend && node --test tests/worker.test.mjs`.

## Sao lưu

- JSON thường: có trường `checksum` SHA-256 để phát hiện sửa đổi; định dạng có `formatVersion` (từ chối bản mới hơn ứng dụng).
- JSON mã hóa: PBKDF2 210.000 vòng + AES-256-GCM; sai mật khẩu hoặc tệp bị sửa đều bị từ chối.
- Bản sao lưu **không** chứa mã truy cập, khóa chính, mã khôi phục hay các khóa nội bộ khác.
