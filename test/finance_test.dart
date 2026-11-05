import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/finance.dart';
import 'package:pos_pengepul/format.dart';
import 'package:pos_pengepul/main.dart';

void main() {
  test('margin harian sama dengan rumus konsep', () {
    final app = AppState();
    final calc = app.finance;
    final day = dateOnly(DateTime.now()).subtract(const Duration(days: 1));
    final s = calc.summarizePeriod(FinancePeriod.day, day);
    expect(s.margin, app.marginOn(day));
    expect(s.purchase, app.purchaseOn(day));
    expect(s.revenue, app.revenueOn(day));
  });

  test('bulan dan tahun = jumlah dari batang-batangnya', () {
    final app = AppState();
    final calc = app.finance;
    final now = DateTime.now();

    final month = FinanceCalculator.startOf(FinancePeriod.month, now);
    final mBuckets = calc.buckets(FinancePeriod.month, month);
    expect(mBuckets.length, DateTime(now.year, now.month + 1, 0).day);
    final mSum = calc.summarizePeriod(FinancePeriod.month, month);
    expect(mBuckets.fold(0, (a, b) => a + b.summary.margin), mSum.margin);
    expect(mBuckets.fold(0, (a, b) => a + b.summary.purchase), mSum.purchase);

    final year = FinanceCalculator.startOf(FinancePeriod.year, now);
    final yBuckets = calc.buckets(FinancePeriod.year, year);
    expect(yBuckets, hasLength(12));
    final ySum = calc.summarizePeriod(FinancePeriod.year, year);
    expect(yBuckets.fold(0, (a, b) => a + b.summary.revenue), ySum.revenue);

    // Data contoh beberapa bulan ke belakang membuat grafik terisi.
    expect(ySum.notaCount, greaterThan(50));
    expect(ySum.revenue, greaterThan(0));
  });

  test('rincian komoditas dan nelayan cocok dengan total pembelian', () {
    final app = AppState();
    final calc = app.finance;
    final from = DateTime(DateTime.now().year - 1);
    final to = DateTime(DateTime.now().year + 1);
    final total = calc.summarize(from, to).purchase;
    expect(calc.byCommodity(from, to).fold(0, (a, c) => a + c.purchase), total);
    expect(calc.topFishers(from, to).fold(0, (a, f) => a + f.total), total);
  });

  testWidgets('halaman Keuangan bisa dibuka dari Beranda', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const PosPengepulApp());
    await tester.tap(find.text('Keuangan'));
    await tester.pumpAndSettle();

    expect(find.text('Progres per hari'), findsOneWidget);
    await tester.tap(find.text('Tahun'));
    await tester.pumpAndSettle();
    expect(find.text('Progres per bulan'), findsOneWidget);
    expect(find.text('Tahun ${DateTime.now().year}'), findsOneWidget);
  });
}
