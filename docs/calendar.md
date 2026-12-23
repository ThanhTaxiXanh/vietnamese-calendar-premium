# Thuật toán lịch Việt Nam (1800–2199)

## Phạm vi

- Từ **01/01/1800** đến **31/12/2199** (146.097 ngày dương lịch) — có kiểm thử khứ hồi toàn bộ phạm vi.
- Quy đổi ngày dương ↔ âm bằng ngày Julius (JDN), không phụ thuộc bảng tra cứu tĩnh.

## Thiên văn

| Thành phần | Cách tính | Nguồn |
| --- | --- | --- |
| Sóc (new moon) | Thuật toán Meeus, *Astronomical Algorithms* ch. 49 (52 số hạng hiệu chỉnh) | Jean Meeus, 2nd ed. |
| Kinh độ biểu kiến Mặt Trời | Công thức thấp chính xác của Meeus (ch. 25) | Jean Meeus |
| Delta T (TT − UT) | Đa thức từng giai đoạn Espenak–Meeus, nội suy 1800–2199 | NASA Eclipse Web Site |
| Múi giờ lịch sử | **UTC+8 trước 1968-01-01**, **UTC+7 từ 1968-01-01** (giờ Hà Nội) | Quy ước phổ biến của các bộ lịch Việt Nam |

Ngày âm bắt đầu tại thời điểm sóc tính theo giờ địa phương (sau khi cộng múi giờ).

## Quy tắc tháng và tháng nhuận

- **Tháng 11** là tháng âm chứa **Đông chí** (Mặt Trời tới kinh độ biểu kiến 270°).
- Năm âm có 12 hoặc 13 tháng.
- **Tháng nhuận** là tháng đầu tiên trong chu kỳ 13 tháng không chứa **trung khí** (khí chính), trong 12 trung khí 30° một.
- Tháng nhuận mang số của tháng đứng trước (ví dụ "tháng 5 nhuận").

## Can Chi

- Can Chi **ngày**: chu kỳ 60 ngày tính theo JDN (mốc JDN 11 = Giáp Tý).
- Can Chi **tháng** theo tiết khí (Dần bắt đầu từ Lập Xuân).
- Can Chi **năm** theo ngày đầu năm âm lịch (Tết), không theo Lập Xuân.

## Ngày tốt xấu, giờ hoàng đạo, hướng

Các bảng **Trực**, **nhị thập bát tú**, **Hỷ thần**, **Tài thần**, **giờ hoàng đạo** là bảng văn hóa dân gian phổ biến, mã hóa trong `lib/core/calendar/almanac.dart`. Ứng dụng hiển thị kèm ghi chú **"Thông tin tham khảo"**.

## Đối chiếu đã kiểm chứng

Các mốc sau được đưa vào `test/calendar_engine_test.dart` (tất cả đạt):

- Tết: 1985-01-21, 1968-01-29, 1969-02-16, 2007-02-17, 2030-02-02, 2053-02-18.
- Nhuận: 1984 không nhuận; **1985 nhuận tháng 2**; 2023 nhuận tháng 2; 2025 nhuận tháng 6; 2028 nhuận tháng 5.
- Số ngày tháng Chạp 2025 là 29 ngày (30 Tết 2025 là 28/01/2025).
- Tiết khí năm 2024: Lập Xuân 04/02/2024, Đông Chí 2024-01-05, Tiểu Hàn 2024-01-06.
- Tết 2024 là 10/02/2024 (Giáp Thìn); Giỗ Tổ 10/3 âm lịch 2024 là 18/04/2024; Rằm tháng Tám 2024 là 17/09/2024.

Nguồn tham khảo thiên văn: Meeus, *Astronomical Algorithms*; NASA (Delta T); `lunar_python` dùng đối chiếu chéo cho các năm cùng múi giờ. Với các năm trước 1968, khác biệt giữa các bộ lịch dùng UTC+7 hay UTC+8 là có thật trong tài liệu; dự án chốt **UTC+8 trước 1968** theo quyết định thiết kế.

## Giới hạn

- Không có chức năng xem sao/chiêm tinh hay bát tự chuyên sâu.
- Ngày tốt xấu chỉ mang tính tham khảo văn hóa.
