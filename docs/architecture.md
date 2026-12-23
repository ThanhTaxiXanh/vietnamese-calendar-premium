# Kiến trúc ứng dụng

## Tổng quan

```
UI (Flutter, Material 3)              lib/features/*, lib/app/*, lib/shared/*
        │ Riverpod (lib/core/providers.dart)
        ▼
Lõi nghiệp vụ (thuần Dart, dễ kiểm thử)
  calendar/ ── thiên văn, quy tắc lịch, tiết khí, ngày tốt xấu
  festivals/ ─ ngày lễ, ngày kỷ niệm
  models/ ──── sự kiện, ghi chú, văn khấn, thời tiết
  repositories/ ─ truy cập SQLite, trộn bản ghi đồng bộ
  security/ ── mật mã (AES-GCM, Ed25519, X25519, PBKDF2)
  backup/ ──── xuất/nhập JSON & mã hóa
  sync/ ────── client đồng bộ E2EE (HTTP + mật mã)
  weather/ ─── Open-Meteo + cache
  reminders/ ─ thông báo cục bộ
        │
        ▼
SQLite (sqflite)  ──►  Cloudflare Worker + D1 (tùy chọn, chỉ bản mã)
```

## Luồng dữ liệu chính

- **Khởi động**: mở SQLite (`AppDatabase.open`, seed 100 bài văn khấn lần đầu), khởi tạo dịch vụ thông báo, khởi động `ProviderScope`.
- **Trang chủ**: các thẻ (Ngày hôm nay, Thời tiết, Ngày tốt xấu & giờ hoàng đạo, Ngày lễ, Sự kiện sắp tới, Lịch tháng) hiển thị theo thứ tự trong `app_settings`, bật/tắt từng thẻ.
- **Thời tiết**: bật thủ công; lấy từ Open-Meteo, lưu `weather_cache`; mất mạng → hiển thị bản lưu kèm nhãn "dữ liệu tạm".
- **Sự kiện**: chọn dương lịch/âm lịch, lặp năm; bộ tính ngày (`EventRecurrence`) xử lý tháng nhuận, 29/02, ngày 30 tháng thiếu; nhắc được lên lịch lại khi lưu.
- **Đồng bộ**: người dùng bật trong Cài đặt → đăng ký hoặc liên kết/khôi phục → đẩy/kéo thủ công; mọi bản ghi được mã hóa trước khi ra khỏi thiết bị.

## Thư viện dùng

| Gói | Vai trò |
| --- | --- |
| `flutter_riverpod` | Quản lý trạng thái |
| `sqflite` (+ `sqflite_common_ffi` cho kiểm thử) | Cơ sở dữ liệu SQLite |
| `flutter_secure_storage` | Lưu khóa/mã khôi phục/token trong Keychain/Keystore |
| `cryptography` | AES-256-GCM, Ed25519, X25519, HKDF, PBKDF2 |
| `http` | Gọi Worker đồng bộ và Open-Meteo |
| `flutter_local_notifications` + `timezone` | Nhắc lịch cục bộ |
| `geolocator` | Vị trí hiện tại (chỉ khi người dùng bật thời tiết theo vị trí) |
| `share_plus` | Chia sẻ bản sao lưu/mã khôi phục |
| `flutter_tts` | Đọc to văn khấn |
| `intl`, `path`, `path_provider` | Định dạng ngày, đường dẫn |

Không dùng WebView, không dùng SDK quảng cáo/analytics.

## Cấu trúc trang

| Thẻ | Tệp | Nội dung |
| --- | --- | --- |
| Lịch | `lib/features/calendar/calendar_page.dart` | Thẻ trang chủ, lịch tháng, chi tiết ngày |
| Sự kiện | `lib/features/events/events_page.dart` | Sự kiện cá nhân, thùng rác, sổ tay |
| Văn khấn | `lib/features/prayers/*` | Danh sách, tìm kiếm, đọc bài, yêu thích, TTS |
| Tiện ích | `lib/features/utilities/utilities_page.dart` | Đổi âm dương, Can Chi, ngày tốt xấu, tiết khí, tuổi mụ, ngày giỗ |
| Cài đặt | `lib/features/settings/settings_page.dart` | Giao diện, thông báo, thời tiết, thẻ trang chủ, sao lưu, đồng bộ |

## Chủ đề giao diện ("Truyền thống hiện đại")

`lib/app/theme.dart`: Material 3, màu chính xanh ngọc (`#0F766E`), nền trắng ngà (`#FBF8F1`), nhấn vàng champagne (`#C9A227`); chế độ tối dùng nền xanh đen; góc bo lớn, thẻ phẳng có viền nhẹ.
