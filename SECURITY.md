# Chính sách bảo mật

## Báo cáo lỗ hổng

Vui lòng **không mở issue công khai** cho lỗ hổng bảo mật. Hãy dùng mục *Security → Report a vulnerability* (Private vulnerability reporting) của kho GitHub này, hoặc liên hệ chủ sở hữu kho (`ThanhTaxiXanh`) qua GitHub.

Thông tin hữu ích: phiên bản ứng dụng, thiết bị, bước tái hiện, ảnh hưởng dự kiến. Chúng tôi cố gắng phản hồi trong vòng 7 ngày.

## Phạm vi

- Ứng dụng Flutter trong `lib/` (mã hóa, sao lưu, đồng bộ, lưu trữ cục bộ).
- Cloudflare Worker trong `backend/worker/` (xác thực, mã liên kết, lưu trữ bản mã).

## Mô hình bảo mật tóm tắt

- Dữ liệu cá nhân **offline-first**; đồng bộ là tùy chọn.
- Bản ghi đồng bộ được mã hóa **AES-256-GCM trên thiết bị**; máy chủ không có khóa giải mã.
- Máy chủ chỉ lưu: mã tài khoản ngẫu nhiên, khóa công khai thiết bị, **băm SHA-256 của mã truy cập**, bản mã ghi chú/sự kiện, phiên bản, tombstone, thời gian.
- Mã khôi phục (256 bit) chỉ dùng để bọc khóa chính; máy chủ chỉ giữ verifier và gói khóa đã mã hóa bằng khóa dẫn xuất từ mã khôi phục.
- Yêu cầu đồng bộ được ký **Ed25519**, có timestamp và nonce một lần.
- Mã truy cập thiết bị, khóa chính, mã khôi phục được lưu trong **Keychain/Keystore** qua `flutter_secure_storage`.

Chi tiết đầy đủ và giới hạn đã biết: [docs/security.md](docs/security.md).

## Không nằm trong phạm vi

- Thiết bị đã bị root/jailbreak hoặc bị kiểm soát bởi kẻ tấn công.
- Máy chủ bị tấn công từ chối dịch vụ (DoS).
- Lộ khóa do người dùng chia sẻ mã khôi phục hoặc mật khẩu sao lưu.
