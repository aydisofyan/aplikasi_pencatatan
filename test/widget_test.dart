import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_pengepul/main.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> keys(WidgetTester tester, List<String> labels) async {
  for (final k in labels) {
    await tester.tap(find.bySemanticsLabel(k).last);
    await tester.pump();
  }
}

Future<void> clearKeys(WidgetTester tester) async {
  await tester.longPress(
    find.bySemanticsLabel(RegExp('Hapus satu angka')).last,
  );
  await tester.pump();
}

void main() {
  testWidgets('Deteksi anomali mencegah salah ketik berat', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 860));
    await tester.pumpWidget(const PosPengepulApp());
    await tester.tap(find.text('Timbang').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Rajungan Super (A)');

    await keys(tester, ['8', '5']);
    expect(find.text('Deteksi anomali: input dicegah'), findsOneWidget);
    expect(find.text('Maksudnya 8,5 kg?'), findsOneWidget);
    await tapText(tester, 'Maksudnya 8,5 kg?');
    expect(find.text('Deteksi anomali: input dicegah'), findsNothing);
  });

  testWidgets('Harga beda tiap timbangan: 36 × 21.000 lalu 21 × 20.000', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 860));
    await tester.pumpWidget(const PosPengepulApp());
    await tester.tap(find.text('Timbang').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Teri Nasi');

    // Timbangan 1: harga 21.000, berat 36 kg.
    await tester.tap(find.bySemanticsLabel(RegExp('Harga timbangan ke-1')));
    await tester.pumpAndSettle();
    await keys(tester, ['2', '1', 'Tiga nol']);
    await tapText(tester, 'Pakai harga ini');
    await keys(tester, ['3', '6']);
    await tapText(tester, 'Simpan timbangan ke-1');
    expect(find.text('Ada timbangan lagi?'), findsOneWidget);

    // Ikannya beda → harga beda 20.000, berat 21 kg.
    await tapText(tester, 'Ya, harga beda');
    await clearKeys(tester);
    await keys(tester, ['2', '0', 'Tiga nol']);
    await tapText(tester, 'Pakai harga ini');
    await keys(tester, ['2', '1']);
    await tapText(tester, 'Simpan timbangan ke-2');
    await tapText(tester, 'Tidak, selesai');

    // Nota: dua baris per harga, dijumlah jadi satu.
    expect(find.text('Nota (2 kali timbang)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('21 kg × Rp 20.000'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('36 kg × Rp 21.000'), findsOneWidget);
    expect(find.text('21 kg × Rp 20.000'), findsOneWidget);
    expect(find.text('Rp 1.176.000'), findsWidgets);
  });
}
