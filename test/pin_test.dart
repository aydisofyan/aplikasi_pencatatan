import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'PIN disimpan sebagai hash dan tetap ada setelah dibuka ulang',
    () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      final first = await AppState.open(db, demo: true);
      expect(first.hasPin, isFalse);
      expect(first.locked, isFalse);

      first.setPin('482915');
      await first.flush();
      final stored = (await db.loadAll(first.commodities)).settings;
      expect(stored['pin.hash'], isNot(contains('482915')));
      expect(stored['pin.salt'], isNotEmpty);

      // Dibuka ulang: langsung terkunci, hanya PIN benar yang membuka.
      final second = await AppState.open(db, demo: true);
      expect(second.hasPin, isTrue);
      expect(second.locked, isTrue);
      expect(second.unlock('111111'), isFalse);
      expect(second.locked, isTrue);
      expect(second.unlock('482915'), isTrue);
      expect(second.locked, isFalse);

      second.clearPin();
      await second.flush();
      final third = await AppState.open(db, demo: true);
      expect(third.hasPin, isFalse);
      expect(third.locked, isFalse);
      await db.close();
    },
  );

  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('layar kunci menutup aplikasi sampai PIN benar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState()
      ..setPin('482915')
      ..lock();
    await tester.pumpWidget(PosPengepulApp(state: app));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan PIN'), findsOneWidget);

    await typePin(tester, '123456');
    expect(find.text('PIN salah. Sisa 4 percobaan.'), findsOneWidget);
    expect(app.locked, isTrue);

    await typePin(tester, '482915');
    expect(app.locked, isFalse);
    expect(find.text('Masukkan PIN'), findsNothing);
    expect(find.text('Pengepul Kaduara Barat'), findsOneWidget);
  });

  testWidgets('aktifkan PIN dari halaman Keamanan', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState();
    await tester.pumpWidget(PosPengepulApp(state: app));
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kunci PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kunci PIN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kunci aplikasi dengan PIN'));
    await tester.pumpAndSettle();

    // PIN berurutan ditolak karena mudah ditebak.
    await typePin(tester, '123456');
    expect(find.textContaining('terlalu mudah'), findsOneWidget);

    await typePin(tester, '482915');
    expect(find.text('Ulangi PIN'), findsOneWidget);
    await typePin(tester, '482915');
    expect(app.hasPin, isTrue);
    expect(app.verifyPin('482915'), isTrue);
    expect(find.text('Ubah PIN'), findsOneWidget);
  });
}
