import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_pengepul/format.dart';
import 'package:pos_pengepul/models.dart';
import 'package:pos_pengepul/widgets/nota_image.dart';

void main() {
  const teri = Commodity(
    id: 'trN',
    name: 'Teri Nasi',
    category: 'Teri',
    buyPrice: 21000,
    maxKg: 120,
    icon: Icons.set_meal_rounded,
  );
  final tx = InboundTx(
    id: 'NT-1',
    fisher: Fisher(id: 'F1', name: 'Budi', boat: 'KM A', phone: '0812'),
    date: DateTime(2026, 11, 1),
    lines: const [
      InboundLine(commodity: teri, weighings: [29, 30], price: 21000),
      InboundLine(commodity: teri, weighings: [17], price: 20000),
    ],
    savingsDeposit: 0,
    balanceAfter: 0,
  );

  test('Baris nota sesuai contoh: judul barang lalu rincian per harga', () {
    final rows = buildNotaRows(tx);
    expect(rows.length, 3);
    expect(rows[0].no, '1');
    expect(rows[0].name, 'Teri Nasi');
    expect(rows[1].name, '29 + 30  (2x)');
    expect(rows[1].weight, '59');
    expect(rows[1].price, '21.000');
    expect(rows[1].total, '1.239.000');
    expect(rows[2].total, '340.000');
    expect(tx.total, 1579000); // Jumlah
  });

  test('Lebih dari 10 baris dibagi ke beberapa lembar', () {
    final rows = [
      for (var i = 0; i < 12; i++) NotaRow(name: 'x$i', isHeader: i.isEven),
    ];
    final pages = paginateNota(rows);
    expect(pages.length, 2);
    expect(pages.every((p) => p.length <= 10), isTrue);
  });

  test('Format angka tanpa sisa floating point', () {
    expect(formatNumber(8.4 + 7.2 + 6.6 + 4.6), '26,8');
    expect(formatNumber(1239000), '1.239.000');
    expect(formatNumber(8.25), '8,25');
    expect(formatNumber(59), '59');
  });
}
