import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/app/app.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/core/reminders/notification_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  testWidgets('Điều hướng 5 thẻ chính và tải thư viện văn khấn từ CSDL', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final database = (await tester.runAsync(() => AppDatabase.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          seedAssets: true,
        )))!;
    addTearDown(() async => tester.runAsync(database.close));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        notificationServiceProvider.overrideWithValue(NotificationService()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
      ],
      child: const LichVietApp(),
    ));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    // Thẻ Lịch
    expect(find.text('Lịch Việt Nam'), findsOneWidget);
    expect(find.text('Hôm nay'), findsWidgets);
    expect(find.text('Lịch'), findsOneWidget);
    expect(find.text('Sự kiện'), findsOneWidget);
    expect(find.text('Văn khấn'), findsOneWidget);
    expect(find.text('Tiện ích'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Thẻ Sự kiện
    await tester.tap(find.text('Sự kiện'));
    await tester.pumpAndSettle();
    expect(find.text('Sự kiện & Sổ tay'), findsOneWidget);
    expect(find.text('Tất cả'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Thẻ Văn khấn: 100 bài được nạp từ assets vào SQLite
    await tester.tap(find.text('Văn khấn').last);
    await tester.pumpAndSettle();
    expect(find.text('Văn khấn'), findsWidgets);
    expect(find.text('100 bài'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Thẻ Tiện ích
    await tester.tap(find.text('Tiện ích').last);
    await tester.pumpAndSettle();
    expect(find.text('Tiện ích'), findsWidgets);
    expect(find.text('Chọn ngày dương'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Thẻ Cài đặt
    await tester.tap(find.text('Cài đặt').last);
    await tester.pumpAndSettle();
    expect(find.text('Cài đặt'), findsWidgets);
    expect(find.text('Chế độ hiển thị'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Thêm sự kiện qua hộp thoại và thấy sự kiện trong danh sách', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final database = (await tester.runAsync(() => AppDatabase.open(
          factory: databaseFactoryFfiNoIsolate,
          path: inMemoryDatabasePath,
          seedAssets: false,
        )))!;
    addTearDown(() async => tester.runAsync(database.close));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        notificationServiceProvider.overrideWithValue(NotificationService()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
      ],
      child: const LichVietApp(),
    ));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sự kiện'));
    await tester.pumpAndSettle();

    // Mở hộp thoại thêm sự kiện
    await tester.tap(find.widgetWithText(FilledButton, 'Thêm').first);
    await tester.pumpAndSettle();
    final titleField = find.byType(TextField);
    expect(titleField, findsWidgets);
    await tester.enterText(titleField.first, 'Sinh nhật mẹ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Lưu
    final saveButton = find.widgetWithText(FilledButton, 'Lưu');
    if (saveButton.evaluate().isNotEmpty) {
      await tester.tap(saveButton);
    } else {
      await tester.tap(find.text('Lưu').last);
    }
    await tester.pumpAndSettle();

    expect(find.text('Sinh nhật mẹ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
