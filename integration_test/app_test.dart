import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vietnamese_calendar_premium/main.dart' as app;

/// On-device smoke test: launches the real app (real plugins, real SQLite
/// file and bundled assets) and walks through the five main tabs.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Khởi động ứng dụng và chuyển qua 5 thẻ chính', (tester) async {
    await app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Lịch Việt Nam'), findsOneWidget);

    for (final tab in ['Sự kiện', 'Văn khấn', 'Tiện ích', 'Cài đặt', 'Lịch']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'Lỗi khi mở thẻ $tab');
    }

    // Văn khấn phải có đủ 100 bài từ gói tài nguyên.
    await tester.tap(find.text('Văn khấn').last);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('100 bài'), findsOneWidget);
  });
}
