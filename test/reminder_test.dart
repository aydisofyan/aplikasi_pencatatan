import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/data/reminders.dart';
import 'package:pos_pengepul/format.dart';
import 'package:pos_pengepul/main.dart';
import 'package:pos_pengepul/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  final today = dateOnly(DateTime.now());
  DateTime at(int hour, {int day = 0}) =>
      DateTime(today.year, today.month, today.day + day, hour);
  Iterable<String> keysOf(List<Reminder> list) =>
      list.map((r) => r.key.split('-').first);

  test('stok yang mengendap memicu pengingat kirim', () {
    final app = AppState();
    // Data contoh: setoran hari ini belum dikirim, stok tertua dari pagi ini.
    expect(keysOf(buildReminders(app, at(9))), isNot(contains('stock')));

    final besok = buildReminders(app, at(9, day: 1));
    final lusa = buildReminders(app, at(9, day: 2));
    final stockBesok = besok.firstWhere((r) => r.key.startsWith('stock'));
    final stockLusa = lusa.firstWhere((r) => r.key.startsWith('stock'));
    expect(stockBesok.level, ReminderLevel.warning);
    expect(stockLusa.level, ReminderLevel.urgent);
    expect(stockLusa.target, ReminderTarget.kirim);
    expect(lusa.first.key, startsWith('stock')); // yang mendesak di atas
  });

  test('sore hari tanpa pengiriman memicu pengingat, hilang setelah kirim', () {
    final app = AppState();
    expect(keysOf(buildReminders(app, at(10))), isNot(contains('ship')));
    expect(keysOf(buildReminders(app, at(16))), contains('ship'));

    app.addShipment(
      driver: app.drivers.first,
      factory: app.factories.first,
      items: [
        for (final c in app.commodities)
          if (app.stockOf(c) > 0)
            (commodity: c, kg: app.stockOf(c), price: c.buyPrice + 5000),
      ],
      at: at(15),
    );
    final after = keysOf(buildReminders(app, at(16)));
    expect(after, isNot(contains('ship')));
    expect(after, isNot(contains('stock')));
  });

  test('pengingat backup, PIN, profil, dan hari kerja', () {
    final app = AppState();
    final keys = keysOf(buildReminders(app, at(9)));
    expect(keys, containsAll(['backup', 'pin', 'profile']));
    expect(keys, isNot(contains('workday')));

    app
      ..setPin('482915')
      ..setProfile(
        const BusinessProfile(owner: 'Pak Aydi', phone: '081234567890'),
      )
      ..shiftWorkDay(1);
    final after = keysOf(buildReminders(app, at(9)));
    expect(after, isNot(contains('pin')));
    expect(after, isNot(contains('profile')));
    expect(after, contains('workday'));
  });

  test('nota dengan anomali hari ini diingatkan untuk dicek', () {
    final app = AppState();
    app.addInbound(
      fisher: app.fishers.first,
      lines: [
        InboundLine(
          commodity: app.commodities.first,
          weighings: const [14],
          price: 95000,
          flagged: true,
        ),
      ],
      savingsDeposit: 0,
      at: at(8),
    );
    expect(keysOf(buildReminders(app, at(9))), contains('flag'));
  });

  test('pengingat yang ditutup dan jadwal notifikasi tersimpan', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final app = await AppState.open(db, demo: true);
    final pin = app.remindersAt(at(9)).firstWhere((r) => r.key == 'pin');
    app
      ..dismissReminder(pin.key)
      ..setShipNotify(const TimeOfDay(hour: 16, minute: 30))
      ..setBackupNotify(true);
    expect(app.remindersAt(at(9)).map((r) => r.key), isNot(contains('pin')));

    await app.flush();
    final reopened = await AppState.open(db, demo: true);
    expect(
      reopened.remindersAt(at(9)).map((r) => r.key),
      isNot(contains('pin')),
    );
    expect(reopened.shipNotifyAt, const TimeOfDay(hour: 16, minute: 30));
    expect(reopened.backupNotify, isTrue);
    // Pengaturan milik HP ini tidak ikut ke file backup.
    expect(await reopened.createBackup(), isNot(contains('notify.ship')));

    reopened.restoreReminders();
    expect(reopened.remindersAt(at(9)).map((r) => r.key), contains('pin'));
    await db.close();
  });

  testWidgets('lonceng di Beranda membuka daftar pengingat', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState();
    await tester.pumpWidget(PosPengepulApp(state: app));
    final count = app.remindersAt(DateTime.now()).length;
    expect(find.byTooltip('Pengingat ($count)'), findsOneWidget);

    await tester.tap(find.byTooltip('Pengingat ($count)'));
    await tester.pumpAndSettle();
    expect(find.text('Kunci PIN belum aktif'), findsOneWidget);

    await tester.ensureVisible(find.text('Kunci PIN belum aktif'));
    final close = find.descendant(
      of: find
          .ancestor(
            of: find.text('Kunci PIN belum aktif'),
            matching: find.byType(Row),
          )
          .first,
      matching: find.byTooltip('Tutup pengingat'),
    );
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.text('Kunci PIN belum aktif'), findsNothing);
    expect(app.dismissedReminders, contains('pin'));
  });
}
