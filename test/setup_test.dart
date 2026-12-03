import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<AppDatabase> freshDb() =>
      AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  test('baru di-install: data kosong dan perlu layar sambutan', () async {
    final db = await freshDb();
    final app = await AppState.open(db);
    expect(app.needsSetup, isTrue);
    expect(app.fishers, isEmpty);
    expect(app.inbounds, isEmpty);
    expect(app.shipments, isEmpty);
    expect(app.totalStockKg, 0);

    app.completeSetup(
      profile: const BusinessProfile(name: 'UD Mina Barokah', owner: 'Aydi'),
    );
    expect(app.needsSetup, isFalse);
    expect(app.fishers, isEmpty); // mulai dari awal
    expect(app.drivers, isEmpty); // tanpa sopir/pabrik rekaan
    expect(app.factories, isEmpty);
    expect(app.activeCommodities, isNotEmpty); // daftar komoditas umum

    // Dibuka ulang: tetap kosong, tidak kembali ke layar sambutan.
    await app.flush();
    final reopened = await AppState.open(db);
    expect(reopened.needsSetup, isFalse);
    expect(reopened.fishers, isEmpty);
    expect(reopened.profile.name, 'UD Mina Barokah');
    expect(reopened.drivers, isEmpty);
    await db.close();
  });

  test('pilihan "coba dengan data contoh" mengisi data rekaan', () async {
    final db = await freshDb();
    final app = await AppState.open(db);
    app.completeSetup(demo: true);
    expect(app.fishers, isNotEmpty);
    expect(app.inbounds, isNotEmpty);
    await app.flush();
    final reopened = await AppState.open(db);
    expect(reopened.fishers.length, app.fishers.length);
    expect(reopened.needsSetup, isFalse);
    await db.close();
  });

  testWidgets('layar sambutan lalu mulai dari awal', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState(seed: false)..needsSetup = true;
    await tester.pumpWidget(PosPengepulApp(state: app));
    expect(find.text('Selamat datang'), findsOneWidget);

    await tester.ensureVisible(find.text('Mulai dari awal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai dari awal'));
    await tester.pumpAndSettle();
    expect(find.text('Isi nama usaha (minimal 3 huruf)'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama usaha'),
      'UD Mina Barokah',
    );
    await tester.ensureVisible(find.text('Mulai dari awal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mulai dari awal'));
    await tester.pumpAndSettle();

    expect(app.needsSetup, isFalse);
    expect(find.text('Selamat datang'), findsNothing);
    expect(find.text('UD Mina Barokah'), findsOneWidget); // judul Beranda
    expect(find.text('Rp 0'), findsWidgets);
  });
}
