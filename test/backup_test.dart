import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/main.dart';
import 'package:pos_pengepul/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('backup_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<AppDatabase> openDb(String name) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/$name');

  test('backup dari HP lama bisa dipulihkan di HP baru', () async {
    // HP lama: ada transaksi baru, harga terakhir, dan PIN.
    final oldDb = await openDb('lama.db');
    final oldApp = await AppState.open(oldDb, demo: true);
    final budi = oldApp.fishers.firstWhere((f) => f.name == 'Budi Santoso');
    final teri = oldApp.commodities.firstWhere((c) => c.id == 'trN');
    oldApp
      ..setLastPrice(teri, 20500)
      ..addInbound(
        fisher: budi,
        lines: [
          InboundLine(commodity: teri, weighings: const [36, 12], price: 21000),
        ],
        savingsDeposit: 100000,
      )
      ..addFisher(name: 'Pak Baru', boat: 'KM Baru', phone: '0812')
      ..setPin('482915');
    final json = await oldApp.createBackup();
    expect(oldApp.lastBackupAt, isNotNull);
    expect(json, isNot(contains('pin.hash'))); // PIN tidak ikut backup

    // HP baru: data contoh awal, lalu dipulihkan dari file backup.
    final newDb = await openDb('baru.db');
    final newApp = await AppState.open(newDb, demo: true);
    final info = AppState.readBackupInfo(json);
    expect(info.fishers, 7);
    expect(info.inbounds, oldApp.inbounds.length);
    await newApp.restoreBackup(info);

    expect(newApp.fishers.length, 7);
    expect(newApp.inbounds.length, oldApp.inbounds.length);
    expect(newApp.shipments.length, oldApp.shipments.length);
    expect(newApp.ledger.length, oldApp.ledger.length);
    expect(
      newApp.fishers.firstWhere((f) => f.id == budi.id).savings,
      budi.savings,
    );
    expect(newApp.lastPriceOf(teri), 20500);
    expect(newApp.stockOf(teri), closeTo(oldApp.stockOf(teri), 0.001));
    expect(newApp.dayMargin, oldApp.dayMargin);
    expect(newApp.hasPin, isFalse);
    expect(newApp.locked, isFalse);

    // Tetap tersimpan setelah aplikasi dibuka ulang.
    await newApp.flush();
    final reopened = await AppState.open(newDb, demo: true);
    expect(reopened.inbounds.length, oldApp.inbounds.length);
    expect(reopened.fishers.length, 7);

    await oldDb.close();
    await newDb.close();
  });

  test('file yang bukan backup ditolak tanpa mengubah data', () async {
    expect(
      () => AppState.readBackupInfo('bukan json'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => AppState.readBackupInfo('{"format":"lain","tables":{}}'),
      throwsA(isA<FormatException>()),
    );

    final db = await openDb('rusak.db');
    final app = await AppState.open(db, demo: true);
    final before = app.inbounds.length;
    final broken = AppState.readBackupInfo(
      '{"format":"${AppDatabase.backupFormat}","version":1,'
      '"tables":{"fishers":[]}}',
    );
    await expectLater(
      app.restoreBackup(broken),
      throwsA(isA<FormatException>()),
    );
    expect(app.inbounds.length, before);
    await db.close();
  });

  testWidgets('Beranda mengingatkan bila belum pernah backup', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(PosPengepulApp(state: AppState()));
    expect(find.text('Data belum pernah dibackup'), findsOneWidget);
    await tester.ensureVisible(find.text('Data belum pernah dibackup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data belum pernah dibackup'));
    await tester.pumpAndSettle();
    expect(find.text('Buat backup & simpan'), findsOneWidget);
    expect(find.text('Pulihkan dari file backup'), findsOneWidget);
  });
}
