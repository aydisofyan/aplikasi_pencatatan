import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/data/finance.dart';
import 'package:pos_pengepul/main.dart';
import 'package:pos_pengepul/models.dart';
import 'package:pos_pengepul/screens/nota_page.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('void_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<AppDatabase> openDb(String name) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/$name');

  InboundLine teri(AppState app, double kg, int price) => InboundLine(
    commodity: app.commodities.firstWhere((c) => c.id == 'trN'),
    weighings: [kg],
    price: price,
  );

  test('batalkan nota mengembalikan stok, tabungan, dan laporan', () async {
    final db = await openDb('a.db');
    final app = await AppState.open(db, demo: true);
    final budi = app.fishers.firstWhere((f) => f.name == 'Budi Santoso');
    final c = app.commodities.firstWhere((c) => c.id == 'trN');
    final stockBefore = app.stockOf(c);
    final savingsBefore = budi.savings;
    final purchaseBefore = app.dayPurchase;
    final notasBefore = app.inbounds.length;
    final savingsInBefore = app.finance
        .summarizePeriod(
          FinancePeriod.day,
          DateTime(app.workDay.year, app.workDay.month, app.workDay.day),
        )
        .savingsIn;

    final tx = app.addInbound(
      fisher: budi,
      lines: [teri(app, 30, 21000)],
      savingsDeposit: 100000,
    );
    expect(app.changeBlocker(tx), isNull);
    app.voidInbound(tx, 'Salah timbang');

    expect(tx.isVoided, isTrue);
    expect(app.inbounds.length, notasBefore);
    expect(app.voidedInbounds, contains(tx));
    expect(app.stockOf(c), closeTo(stockBefore, 0.001));
    expect(budi.savings, savingsBefore);
    expect(app.dayPurchase, purchaseBefore);
    expect(app.ledger.first.note, 'Batal nota ${tx.id}');
    // Setoran tabungan nota batal tidak ikut laporan keuangan.
    expect(
      app.finance
          .summarizePeriod(
            FinancePeriod.day,
            DateTime(app.workDay.year, app.workDay.month, app.workDay.day),
          )
          .savingsIn,
      savingsInBefore,
    );

    // Tersimpan: dibuka ulang tetap batal, stok tetap.
    await app.flush();
    final reopened = await AppState.open(db, demo: true);
    final again = reopened.voidedInbounds.firstWhere((t) => t.id == tx.id);
    expect(again.voidReason, 'Salah timbang');
    expect(reopened.inbounds.where((t) => t.id == tx.id), isEmpty);
    expect(
      reopened.stockOf(reopened.commodities.firstWhere((c) => c.id == 'trN')),
      closeTo(stockBefore, 0.001),
    );
    expect(
      reopened.fishers.firstWhere((f) => f.id == budi.id).savings,
      savingsBefore,
    );
    await db.close();
  });

  test('koreksi nota mengganti nota lama dengan tanggal yang sama', () {
    final app = AppState();
    final budi = app.fishers.firstWhere((f) => f.name == 'Budi Santoso');
    final old = app.addInbound(
      fisher: budi,
      lines: [teri(app, 36, 21000)],
      savingsDeposit: 0,
    );
    final fresh = app.replaceInbound(
      old,
      fisher: budi,
      lines: [teri(app, 36, 21000), teri(app, 21, 20000)],
      savingsDeposit: 50000,
    );
    expect(old.isVoided, isTrue);
    expect(old.replacedBy, fresh.id);
    expect(fresh.date, old.date);
    expect(fresh.total, 1176000);
    expect(app.correctionSource(fresh), same(old));
    expect(app.inboundMessage(fresh), contains('Koreksi dari nota ${old.id}'));
  });

  test('tidak bisa batal bila barang sudah dikirim atau tabungan ditarik', () {
    final app = AppState();
    final budi = app.fishers.firstWhere((f) => f.name == 'Budi Santoso');
    final c = app.commodities.firstWhere((c) => c.id == 'trN');

    final tx = app.addInbound(
      fisher: budi,
      lines: [teri(app, 30, 21000)],
      savingsDeposit: 0,
    );
    app.addShipment(
      driver: app.drivers.first,
      factory: app.factories.first,
      items: [(commodity: c, kg: app.stockOf(c), price: 30000)],
    );
    expect(app.changeBlocker(tx), contains('sudah dikirim'));

    final tx2 = app.addInbound(
      fisher: budi,
      lines: [teri(app, 10, 21000)],
      savingsDeposit: 200000,
    );
    app.withdraw(budi, budi.savings);
    expect(app.changeBlocker(tx2), contains('sudah ada yang ditarik'));
  });

  test('database versi lama (tanpa kolom batal) ikut ter-upgrade', () async {
    final path = '${dir.path}/lama.db';
    // Buat database versi 1 dengan tabel inbounds lama.
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE inbounds (id TEXT PRIMARY KEY, fisher_id TEXT NOT '
            'NULL, date INTEGER NOT NULL, savings_deposit INTEGER NOT NULL, '
            'balance_after INTEGER NOT NULL)',
          );
        },
      ),
    );
    await old.close();

    final upgraded = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: path,
    );
    final cols = await upgraded.db.rawQuery('PRAGMA table_info(inbounds)');
    expect(
      cols.map((c) => c['name']),
      containsAll(['void_at', 'void_reason', 'replaced_by']),
    );
    await upgraded.close();
  });

  testWidgets('batalkan nota dari halaman nota', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState();
    final tx = app.addInbound(
      fisher: app.fishers.first,
      lines: [teri(app, 12, 21000)],
      savingsDeposit: 0,
    );
    await tester.pumpWidget(PosPengepulApp(state: app));
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => NotaPage(tx: tx)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Koreksi atau batalkan nota'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batalkan nota'));
    await tester.pumpAndSettle();
    expect(find.text('Batalkan nota ${tx.id}?'), findsOneWidget);
    await tester.ensureVisible(find.text('Nota dobel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nota dobel'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Batalkan nota'));
    await tester.pumpAndSettle();

    expect(tx.isVoided, isTrue);
    expect(tx.voidReason, 'Nota dobel');
    expect(find.textContaining('Nota ini DIBATALKAN'), findsOneWidget);
  });
}
