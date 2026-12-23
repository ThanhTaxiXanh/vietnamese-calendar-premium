# Nhật ký thay đổi

## 1.0.0 — 23/12/2026

Phiên bản đầu tiên.

### Thêm mới

- Bộ tính lịch Việt Nam 1800–2199: ngày âm/dương, tháng nhuận, Can Chi, tiết khí, ngày tốt xấu, giờ hoàng đạo, Hỷ thần, Tài thần, hướng xuất hành; múi giờ lịch sử UTC+8 (trước 1968) / UTC+7 (từ 1968).
- Ứng dụng Flutter Material 3 với 5 thẻ: Lịch, Sự kiện, Văn khấn, Tiện ích, Cài đặt; giao diện sáng/tối, cỡ chữ tùy chỉnh, thứ tự thẻ trang chủ tùy biến.
- Sự kiện cá nhân (dương lịch/âm lịch, lặp hằng năm, tháng nhuận, nhắc trước), sổ tay ghi chú, thùng rác khôi phục.
- Thư viện 100 bài văn khấn (11 nhóm), tìm kiếm, yêu thích, lịch sử đọc, đọc to TTS.
- Tiện ích: đổi âm dương, tra cứu Can Chi, ngày tốt xấu, tiết khí, tuổi mụ, ngày giỗ.
- Thời tiết Open-Meteo (tùy chọn) có bộ nhớ đệm ngoại tuyến.
- Sao lưu/khôi phục JSON và JSON mã hóa AES-256-GCM (PBKDF2).
- Đồng bộ mã hóa đầu cuối với Cloudflare Worker + D1: đăng ký, mã liên kết thiết bị, mã khôi phục, đẩy/kéo có xung đột LWW, thu hồi thiết bị, chống phát lại.
- Cơ sở dữ liệu SQLite 13 bảng, migration v1 → v2 không mất dữ liệu.
- Kiểm thử: 93 kiểm thử Flutter (55 lịch, 14 sự kiện, 6 CSDL, 11 mã hóa/sao lưu, 5 đồng bộ, 2 widget), 12 kiểm thử backend, 1 smoke test thiết bị (integration_test).
- Workflow GitHub Actions: CI, flutter-test, android-build, ios-build, backend-test, release, security-audit.
