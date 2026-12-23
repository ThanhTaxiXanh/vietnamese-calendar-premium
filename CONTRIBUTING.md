# Đóng góp

Cảm ơn bạn quan tâm đến Lịch Việt Nam Premium.

## Quy trình

1. Mở issue mô tả vấn đề hoặc đề xuất.
2. Tạo nhánh từ `main`: `feat/...`, `fix/...`, `docs/...`.
3. Chạy kiểm tra trước khi mở pull request:

```bash
flutter pub get
flutter analyze
flutter test
node --test backend/tests/worker.test.mjs   # nếu sửa backend
```

4. Giữ pull request nhỏ, tập trung một thay đổi; ghi rõ phần nào đã kiểm chứng và phần nào chưa.

## Quy ước mã

- Dart: theo `analysis_options.yaml` (flutter_lints). Ưu tiên hàm thuần, ít phụ thuộc cho lõi lịch và mã hóa để dễ kiểm thử.
- Không thêm dịch vụ trả phí hoặc gói thương mại; ngân sách dự án là 0 đồng.
- Không thêm WebView cho nội dung lịch/văn khấn.
- Mọi thông tin ngày tốt xấu, giờ hoàng đạo, văn khấn phải ghi rõ mang tính **tham khảo**.
- Không sao chép văn khấn hay dữ liệu có bản quyền; nội dung mới phải ghi nguồn/biên soạn và giấy phép.
- Không đưa khóa bí mật, keystore, `key.properties`, `.env` vào repo.

## Kiểm thử lịch

Khi sửa thuật toán lịch, thêm ngày đối chiếu có nguồn kiểm chứng (ví dụ Tết, tháng nhuận, tiết khí) vào `test/calendar_engine_test.dart`. Xem [docs/calendar.md](docs/calendar.md).
