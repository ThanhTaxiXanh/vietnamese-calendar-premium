# Cơ sở dữ liệu (SQLite)

Tệp: `lib/core/database/app_database.dart` (sqflite). Phiên bản schema: **2**.

## Bảng

| Bảng | Mục đích | Ghi chú |
| --- | --- | --- |
| `calendar_metadata` | Khóa/phiên bản dữ liệu lịch, cờ khởi tạo | Tuân thủ yêu cầu bảng bắt buộc |
| `calendar_events` | Ngày lễ, ngày kỷ niệm dùng chung | Có trường nguồn/loại (chính thức, truyền thống), chỉ đọc với người dùng |
| `personal_events` | Sự kiện cá nhân | `system` (solar/lunar), `is_leap_month`, `repeat_annually`, `reminder_minutes`, `reminder_enabled`, `deleted_at` (xóa mềm), `version` (đồng bộ) |
| `reminders` | Lịch nhắc đã lên | Liên kết `event_id`, `remind_at` |
| `notes` | Sổ tay ghi chú | `type` (note/todo), `is_done`, `deleted_at`, `version` |
| `prayer_articles` | 100 bài văn khấn | `source`, `license`, `version`, `tags`; nạp từ `assets/data/prayers.json` |
| `prayer_favorites` | Bài văn khấn yêu thích | PK `prayer_id` |
| `prayer_history` | Lịch sử đọc | `prayer_id`, `read_at` (bảng thêm ở v2) |
| `weather_cache` | Bộ nhớ đệm thời tiết | JSON dự báo, `fetched_at`, vị trí |
| `sync_devices` | Thiết bị đã biết | `id` = mã thiết bị phía máy chủ, `status`, `last_sync_at` |
| `sync_metadata` | Con trỏ đồng bộ | `last_pushed_at`, `last_pulled_at`, `account_id`, `device_token`… |
| `conflict_records` | Xung đột đồng bộ | Lưu bản cục bộ và bản máy chủ (đã giải mã) để đối chiếu |
| `app_settings` | Cài đặt khóa/giá trị | `theme_mode`, `font_scale`, `weather_enabled`, `home_card_order`, `sync_base_url`… |

Lưu ý: `sync_metadata` chứa **mã truy cập thiết bị** đã cấp; mã này không phải khóa giải mã dữ liệu và có thể bị thu hồi. Khóa chính, mã khôi phục và khóa bí mật thiết bị nằm trong `flutter_secure_storage` (Keychain/Keystore), không nằm trong SQLite.

## Migration

- `createSchemaV1(db)`: lược đồ phiên bản 1 (giữ nguyên để kiểm thử nâng cấp).
- `_upgradeToV2(db)`: thêm bảng `prayer_history` và chỉ mục; không xóa/không sửa dữ liệu cũ.
- `onUpgrade` chạy tuần tự các bước nâng cấp theo phiên bản cũ; mọi lệnh đều dùng `IF NOT EXISTS` để an toàn khi chạy lại.
- Kiểm thử: `test/database_test.dart` tạo CSDL v1, chèn sự kiện + cài đặt, mở bằng phiên bản hiện tại và xác nhận dữ liệu còn nguyên.

## Ghi chú đồng bộ

- Bản ghi sự kiện/ghi chú có `version` tăng dần và `deleted_at` (tombstone) để truyền xóa.
- Hợp nhất khi kéo về: phiên bản lớn hơn thắng; cùng phiên bản khác nội dung → ghi vào `conflict_records`.
- Khi đẩy lên gặp xung đột, bản cục bộ được tăng `version` lên `remote + 1` và đẩy lại một lần.
