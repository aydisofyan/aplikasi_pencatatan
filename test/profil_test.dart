import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/main.dart';
import 'package:pos_pengepul/screens/profil_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('profil usaha dan tema tersimpan dan dipakai di pesan WA', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final app = await AppState.open(db, demo: true);
    expect(app.profile.name, BusinessProfile.defaultName);
    expect(app.profile.initials, 'KB');

    app
      ..setProfile(
        const BusinessProfile(
          name: 'UD Mina Barokah',
          owner: 'Pak Aydi',
          address: 'Kaduara Barat, Pamekasan',
          phone: '0812-3456-7890',
        ),
      )
      ..setThemeMode(ThemeMode.system);
    expect(app.profile.initials, 'UM');
    expect(app.profile.fileSlug, 'UD_Mina_Barokah');
    expect(
      app.inboundMessage(app.inbounds.first),
      startsWith('*NOTA SETORAN — UD MINA BAROKAH*'),
    );
    expect(
      app.shipmentMessage(app.shipments.first),
      startsWith('*SURAT JALAN — UD MINA BAROKAH*'),
    );

    await app.flush();
    final reopened = await AppState.open(db, demo: true);
    expect(reopened.profile.name, 'UD Mina Barokah');
    expect(reopened.profile.owner, 'Pak Aydi');
    expect(reopened.profile.phone, '0812-3456-7890');
    expect(reopened.themeMode, ThemeMode.system);
    await db.close();
  });

  testWidgets('ubah nama usaha dari halaman Profil', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final app = AppState();
    await tester.pumpWidget(PosPengepulApp(state: app));
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil usaha'), findsOneWidget);
    expect(find.text('Backup & pulihkan'), findsOneWidget);

    await tester.tap(find.text('Profil usaha'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama usaha'),
      'UD',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nama usaha minimal 3 huruf'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Nama usaha'),
      'UD Mina Barokah',
    );
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(app.profile.name, 'UD Mina Barokah');
    expect(find.text('UD Mina Barokah'), findsOneWidget); // kartu Profil

    await tester.scrollUntilVisible(
      find.text('Gelap'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ProfilScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();
    expect(app.themeMode, ThemeMode.dark);
  });
}
