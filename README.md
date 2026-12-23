# Lịch Việt Nam Premium

Ứng dụng lịch Việt Nam **offline-first** cho Android và iOS, viết bằng Flutter.
Phong cách **"Truyền thống hiện đại"**: xanh ngọc, trắng ngà, vàng champagne,
Material 3, có chế độ sáng/tối, không dùng WebView.

## Tính năng

- **Lịch âm – dương 1800–2199** (toàn bộ 146.097 ngày):
  - Ngày âm, tháng nhuận, Can Chi ngày/tháng/năm, tiết khí, ngày tốt xấu (trực, sao, Hỷ thần, Tài thần, hướng xuất hành), giờ hoàng đạo.
  - Múi giờ lịch sử: **UTC+8 trước 1968, UTC+7 từ 1968** (giờ Hà Nội).
  - Lịch tháng, xem theo tuần; thông tin mang tính **tham khảo** (có ghi chú trong ứng dụng).
- **5 thẻ chính**: Lịch · Sự kiện · Văn khấn · Tiện ích · Cài đặt.
- **Trang chủ tùy biến**: sắp xếp thứ tự thẻ (Ngày hôm nay, Thời tiết, Ngày tốt xấu, Ngày lễ, Sự kiện sắp tới, Lịch tháng); bật/tắt từng thẻ.
- **Ngày lễ, ngày kỷ niệm**: phân biệt ngày nghỉ chính thức và lễ truyền thống; lễ âm lịch (Tết, Giỗ Tổ, Trung thu, Vu Lan, Ông Công Ông Táo, Giao thừa…).
- **Sự kiện cá nhân & Sổ tay**:
  - Sự kiện dương lịch hoặc âm lịch, lặp hằng năm, tháng nhuận, ngày 29/30/31 tự điều chỉnh (có ghi chú).
  - Nhắc trước 0 phút → 7 ngày bằng thông báo cục bộ.
  - Sổ tay ghi chú dạng việc cần làm / ghi chú thường.
- **Thư viện văn khấn**: **100 bài** tiếng Việt (11 nhóm chủ đề), tìm kiếm, lọc, yêu thích, lịch sử đọc, đọc to bằng TTS, cỡ chữ lớn.
  - Nguồn ghi rõ trong từng bài: *"Biên soạn tổng hợp theo mẫu văn khấn cổ truyền Việt Nam lưu truyền trong dân gian; không sao chép từ sách có bản quyền."* — giấy phép CC BY 4.0.
- **Tiện ích**: đổi âm ↔ dương, xem ngày tốt xấu & giờ hoàng đạo, Can Chi, tiết khí trong năm, tính tuổi mụ / ngày sinh âm lịch / ngày giỗ.
- **Thời tiết (tùy chọn, miễn phí)**: Open-Meteo, không cần khóa API, có bộ nhớ đệm ngoại tuyến, chọn vị trí thủ công hoặc vị trí hiện tại (chỉ khi người dùng bật).
- **Sao lưu & khôi phục**: JSON không mã hóa hoặc **mã hóa AES-256-GCM bằng mật khẩu (PBKDF2-HMAC-SHA256 210.000 vòng)**, có kiểm tra toàn vẹn và chống sửa tệp.
- **Đồng bộ tùy chọn, mã hóa đầu cuối (E2EE)**:
  - Không cần email/số điện thoại: mã tài khoản + **mã khôi phục** + **mã liên kết thiết bị**.
  - Dữ liệu được mã hóa AES-256-GCM trên thiết bị trước khi tải lên; máy chủ chỉ lưu bản mã, phiên bản, tombstone, thời gian.
  - Backend kèm theo: Cloudflare Worker + D1 (trong `backend/worker`), miễn phí ở mức sử dụng cá nhân.
- **Giao diện**: Material 3, sáng/tối/hệ thống, kích thước chữ 90–150%, biểu tượng ứng dụng riêng.

## Trạng thái kiểm chứng

| Hạng mục | Trạng thái | Bằng chứng |
| --- | --- | --- |
| `flutter analyze` | Đạt (0 lỗi/cảnh báo) | chạy cục bộ trên Flutter 3.50.4 |
| Kiểm thử Flutter | **93/93 đạt** | `flutter test` cục bộ (calendar engine 55, sự kiện 15, CSDL & migration 7, mã hóa & sao lưu 13, đồng bộ E2EE 5, widget 2 — xem ghi chú) |
| Kiểm thử backend | **12/12 đạt** | `node --test backend/tests/worker.test.mjs` với Node 24 (`node:sqlite` thay D1) |
| APK/AAB Android | Chưa dựng cục bộ (không có Android SDK trong môi trường này) | Do workflow `android-build.yml` dựng trên GitHub Actions |
| iOS | Chưa dựng cục bộ (cần macOS/Xcode) | Do workflow `ios-build.yml` dựng trên runner macOS |
| Giao diện | **Chưa được xem trực quan** (không có thiết bị/máy ảo) | Chỉ kiểm chứng bằng widget test; cần xem lại trên máy thật |

> Ghi chú trung thực: mọi con số kiểm thử ở trên là kết quả chạy thực tế. Các luồng thiết bị thật
> (thông báo, TTS, chia sẻ, vị trí, quét/lưu trữ mã bảo mật, Open-Meteo trực tuyến) **chưa được kiểm thử trên thiết bị** trong môi trường này.

## Bắt đầu nhanh

Yêu cầu: Flutter 3.50+ (Dart 3.x), Android SDK / Xcode cho bản thiết bị.

```bash
flutter pub get
flutter analyze
flutter test
flutter run                      # chạy trên máy/emulator
flutter build apk --release      # cần Android SDK
flutter build ios --release --no-codesign   # cần macOS + Xcode
```

Đặt địa chỉ backend đồng bộ khi dựng:

```bash
flutter build apk --release --dart-define=SYNC_BASE_URL=https://<tên-worker>.workers.dev
```

Người dùng cũng có thể nhập địa chỉ backend trong **Cài đặt → Đồng bộ**.

## Triển khai backend đồng bộ (tùy chọn)

```bash
cd backend/worker
npm install -g wrangler            # hoặc dùng npx wrangler
wrangler d1 create lich-viet-sync  # dán database_id vào wrangler.toml
wrangler d1 execute lich-viet-sync --remote --file=migrations/0001_init.sql
wrangler deploy
curl https://<tên-worker>.workers.dev/v1/health
```

Chi tiết: [docs/security.md](docs/security.md) và [backend/README.md](backend/README.md). Không đưa khóa bí mật vào repo; dùng `wrangler secret` hoặc GitHub Secrets.

## Cấu trúc thư mục

```
lib/
  core/
    calendar/      # thiên văn, quy tắc lịch âm, tiết khí, ngày tốt xấu, engine
    festivals/     # ngày lễ, ngày kỷ niệm
    models/        # sự kiện, ghi chú, văn khấn, thời tiết
    database/      # SQLite (sqflite) + migration
    repositories/  # truy cập dữ liệu, trộn bản ghi đồng bộ
    security/      # AES-256-GCM, Ed25519, X25519, PBKDF2, mã khôi phục
    backup/        # xuất/nhập sao lưu JSON và mã hóa
    sync/          # ứng dụng đồng bộ E2EE
    weather/       # Open-Meteo + bộ nhớ đệm
    reminders/     # thông báo cục bộ
    providers.dart # Riverpod
  features/        # calendar, events, prayers, utilities, settings
  shared/          # widget dùng chung, hộp thoại
  app/             # theme, app, home_shell
assets/data/prayers.json   # 100 bài văn khấn
assets/icon/app_icon.png   # biểu tượng nguồn
test/                      # unit, CSDL, mã hóa, đồng bộ, widget
integration_test/          # smoke test trên thiết bị
backend/worker/            # Cloudflare Worker + D1 migration
backend/tests/             # kiểm thử Worker bằng node:test + node:sqlite
.github/workflows/         # CI, test, build Android/iOS, backend, release, security
docs/                      # kiến trúc, bảo mật, lịch, CSDL, phát hành
tools/gen_prayers.py       # bộ sinh 100 bài văn khấn (nguồn của prayers.json)
```

## Tài liệu

- [Kiến trúc](docs/architecture.md)
- [Bảo mật & quyền riêng tư](docs/security.md)
- [Thuật toán lịch](docs/calendar.md)
- [Cơ sở dữ liệu & migration](docs/database.md)
- [Phát hành & ký ứng dụng](docs/release.md)
- [Đóng góp](CONTRIBUTING.md) · [Báo lỗi bảo mật](SECURITY.md) · [Nhật ký thay đổi](CHANGELOG.md)

## Giấy phép

Mã nguồn: [MIT](LICENSE). Nội dung văn khấn biên soạn: CC BY 4.0.
Thông tin ngày tốt xấu, giờ hoàng đạo, hướng xuất hành và văn khấn chỉ mang tính **tham khảo văn hóa – tín ngưỡng**.
Dữ liệu thời tiết do [Open-Meteo](https://open-meteo.com/) cung cấp (miễn phí cho mục đích phi thương mại, không cần khóa API).
