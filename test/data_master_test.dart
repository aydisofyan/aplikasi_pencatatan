import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/main.dart';
import 'package:pos_pengepul/models.dart';
import 'package:pos_pengepul/screens/profil_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('master_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<AppDatabase> openDb(String name) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/$name');

  test('data master tersimpan, riwayat lama tetap utuh', () async {
    final db = await openDb('a.db');
    final app = await AppState.open(db, demo: true);
    final teri = app.commodities.firstWhere((c) => c.id == 'trN');
    final jengki = app.commodities.firstWhere((c) => c.id == 'trJ');
    final teriNotas = app.inbounds
        .where((t) => t.lines.any((l) => l.commodity.id == 'trN'))
        .length;
    expect(teriNotas, greaterThan(0));

    // Validasi nama
    expect(app.commodityNameError('teri nasi'), 'Nama komoditas sudah ada');
    expect(app.commodityNameError('Teri Nasi', exceptId: 'trN'), isNull);
    expect(app.listNameError(app.drivers, ' cak rofik '), 'Nama sudah ada');

    final udang = app.addCommodity(
      name: 'Udang Vaname',
      category: 'Udang',
      buyPrice: 55000,
      maxKg: 40,
    );
    app
      ..updateCommodity(
        teri,
        name: 'Teri Nasi Super',
        category: 'Teri',
        buyPrice: 45000,
        maxKg: 80,
        active: true,
      )
      ..updateCommodity(
        jengki,
        name: jengki.name,
        category: jengki.category,
        buyPrice: jengki.buyPrice,
        maxKg: jengki.maxKg,
        active: false,
      )
      ..addListItem(app.drivers, 'Pak Darto')
      ..renameListItem(app.factories, 'UD Mina Sejahtera', 'UD Mina Makmur');
    expect(app.removeListItem(app.drivers, 'Mas Hafid'), isTrue);

    expect(app.activeCommodities.map((c) => c.id), isNot(contains('trJ')));
    expect(app.activeCommodities.last.name, 'Udang Vaname');
    expect(udang.icon, isNotNull);
    // Batas wajar baru langsung dipakai deteksi anomali.
    expect(app.checkWeight(teri, 90).level, AnomalyLevel.critical);

    await app.flush();
    final reopened = await AppState.open(db, demo: true);
    final teri2 = reopened.commodities.firstWhere((c) => c.id == 'trN');
    expect(teri2.name, 'Teri Nasi Super');
    expect(teri2.buyPrice, 45000);
    expect(teri2.maxKg, 80);
    expect(
      reopened.commodities.firstWhere((c) => c.id == 'trJ').active,
      isFalse,
    );
    expect(reopened.commodities.map((c) => c.name), contains('Udang Vaname'));
    expect(reopened.drivers, ['Cak Rofik', 'Pak Sutrisno', 'Pak Darto']);
    expect(reopened.factories, contains('UD Mina Makmur'));
    // Nota lama tetap menunjuk komoditas yang sama, dengan nama barunya.
    final notas = reopened.inbounds
        .where((t) => t.lines.any((l) => l.commodity.id == 'trN'))
        .toList();
    expect(notas.length, teriNotas);
    expect(
      notas.first.lines.firstWhere((l) => l.commodity.id == 'trN').commodity,
      same(teri2),
    );
    await db.close();
  });

  test('sopir dan pabrik terakhir tidak bisa dihapus', () {
    final app = AppState();
    while (app.factories.length > 1) {
      expect(app.removeListItem(app.factories, app.factories.first), isTrue);
    }
    expect(app.removeListItem(app.factories, app.factories.first), isFalse);
    expect(app.factories, hasLength(1));
  });

  test('data master ikut backup dan pulihkan', () async {
    final oldDb = await openDb('lama.db');
    final oldApp = await AppState.open(oldDb, demo: true);
    oldApp.addCommodity(
      name: 'Cumi Kering',
      category: 'Cumi',
      buyPrice: 70000,
      maxKg: 20,
    );
    final json = await oldApp.createBackup();

    final newDb = await openDb('baru.db');
    final newApp = await AppState.open(newDb, demo: true);
    expect(
      newApp.commodities.map((c) => c.name),
      isNot(contains('Cumi Kering')),
    );
    await newApp.restoreBackup(AppState.readBackupInfo(json));
    expect(newApp.commodities.map((c) => c.name), contains('Cumi Kering'));
    await oldDb.close();
    await newDb.close();
  });

  testWidgets('komoditas baru muncul di menu Timbang', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState();
    await tester.pumpWidget(PosPengepulApp(state: app));
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data master'));
    await tester.pumpAndSettle();
    expect(find.text('Teri Nasi'), findsOneWidget);

    await tester.tap(find.text('Komoditas').last); // tombol tambah
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama komoditas'),
      'Udang Vaname',
    );
    await tester.tap(find.text('Udang'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Harga acuan'),
      '55000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Batas wajar'),
      '40',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Udang Vaname'), findsOneWidget);
    expect(app.activeCommodities.last.buyPrice, 55000);

    // Kembali ke Beranda lalu buka tab Timbang.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
    }
    expect(find.byType(ProfilScreen), findsNothing);
    await tester.tap(find.text('Timbang').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Udang Vaname'));
    expect(find.text('Udang Vaname'), findsOneWidget);
  });
}
