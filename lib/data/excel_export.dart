import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../format.dart';
import '../models.dart';

/// Susun laporan Excel (.xlsx) dari data aplikasi. Excel hanya dipakai
/// sebagai laporan untuk dibaca/dicetak, bukan tempat menyimpan data.
///
/// [from]/[to] membatasi periode (inklusif, per hari); null = semua data.
Uint8List buildExcelReport({
  required List<InboundTx> inbounds,
  required List<Shipment> shipments,
  required List<SavingsEntry> ledger,
  required List<Fisher> fishers,
  DateTime? from,
  DateTime? to,
}) {
  bool inRange(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (from != null &&
        day.isBefore(DateTime(from.year, from.month, from.day))) {
      return false;
    }
    if (to != null && day.isAfter(DateTime(to.year, to.month, to.day))) {
      return false;
    }
    return true;
  }

  // Urut dari yang paling lama agar enak dibaca sebagai buku catatan.
  final txs = inbounds.where((t) => inRange(t.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final ships = shipments.where((s) => inRange(s.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final entries = ledger.where((e) => inRange(e.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  final excel = Excel.createExcel();
  final header = CellStyle(
    bold: true,
    backgroundColorHex: ExcelColor.fromHexString('#1E3A5F'),
    fontColorHex: ExcelColor.white,
  );
  final bold = CellStyle(bold: true);

  CellValue t(String v) => TextCellValue(v);
  CellValue i(int v) => IntCellValue(v);
  CellValue d(double v) => DoubleCellValue(double.parse(v.toStringAsFixed(2)));
  String date(DateTime v) => formatDate(v);

  Sheet sheet(String name, List<String> columns, List<double> widths) {
    final s = excel[name];
    s.appendRow([for (final c in columns) t(c)]);
    for (var c = 0; c < columns.length; c++) {
      s
              .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0))
              .cellStyle =
          header;
      s.setColumnWidth(c, widths[c]);
    }
    return s;
  }

  void totalRow(Sheet s, List<CellValue?> row) {
    s.appendRow(row);
    final r = s.maxRows - 1;
    for (var c = 0; c < row.length; c++) {
      s
              .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r))
              .cellStyle =
          bold;
    }
  }

  // 1. Rekap harian: margin = uang dari pabrik − uang dibayar ke nelayan.
  final rekap = sheet(
    'Rekap Harian',
    [
      'Tanggal',
      'Uang dari pabrik',
      'Dibayar ke nelayan',
      'Margin',
      'Kg masuk',
      'Kg dikirim',
    ],
    [14, 18, 20, 16, 12, 12],
  );
  final days = <DateTime>{
    for (final x in txs) DateTime(x.date.year, x.date.month, x.date.day),
    for (final x in ships) DateTime(x.date.year, x.date.month, x.date.day),
  }.toList()..sort();
  var sumRev = 0, sumBuy = 0;
  var sumIn = 0.0, sumOut = 0.0;
  for (final day in days) {
    final rev = ships
        .where((s) => isSameDay(s.date, day))
        .fold(0, (a, s) => a + s.revenue);
    final buy = txs
        .where((x) => isSameDay(x.date, day))
        .fold(0, (a, x) => a + x.total);
    final kgIn = txs
        .where((x) => isSameDay(x.date, day))
        .fold(0.0, (a, x) => a + x.totalKg);
    final kgOut = ships
        .where((s) => isSameDay(s.date, day))
        .fold(0.0, (a, s) => a + s.totalKg);
    sumRev += rev;
    sumBuy += buy;
    sumIn += kgIn;
    sumOut += kgOut;
    rekap.appendRow([
      t(date(day)),
      i(rev),
      i(buy),
      i(rev - buy),
      d(kgIn),
      d(kgOut),
    ]);
  }
  totalRow(rekap, [
    t('TOTAL'),
    i(sumRev),
    i(sumBuy),
    i(sumRev - sumBuy),
    d(sumIn),
    d(sumOut),
  ]);

  // 2. Nota setoran (satu baris per nota).
  final nota = sheet(
    'Nota Setoran',
    [
      'Tanggal',
      'Jam',
      'No Nota',
      'Nelayan',
      'Perahu',
      'Kali timbang',
      'Total kg',
      'Total nota',
      'Masuk tabungan',
      'Tunai diterima',
    ],
    [12, 8, 12, 20, 20, 13, 10, 14, 15, 15],
  );
  for (final x in txs) {
    nota.appendRow([
      t(date(x.date)),
      t(formatTime(x.date)),
      t(x.id),
      t(x.fisher.name),
      t(x.fisher.boat),
      i(x.weighCount),
      d(x.totalKg),
      i(x.total),
      i(x.savingsDeposit),
      i(x.cash),
    ]);
  }
  totalRow(nota, [
    t('TOTAL'),
    null,
    null,
    null,
    null,
    i(txs.fold(0, (a, x) => a + x.weighCount)),
    d(txs.fold(0.0, (a, x) => a + x.totalKg)),
    i(txs.fold(0, (a, x) => a + x.total)),
    i(txs.fold(0, (a, x) => a + x.savingsDeposit)),
    i(txs.fold(0, (a, x) => a + x.cash)),
  ]);

  // 3. Rincian timbang (satu baris per harga, sama seperti di nota).
  final rinci = sheet(
    'Rincian Timbang',
    [
      'Tanggal',
      'No Nota',
      'Nelayan',
      'Barang',
      'Rincian timbangan',
      'Kali',
      'Berat (kg)',
      'Harga/kg',
      'Total',
      'Anomali',
    ],
    [12, 12, 20, 22, 26, 7, 11, 12, 14, 10],
  );
  for (final x in txs) {
    for (final l in x.lines) {
      rinci.appendRow([
        t(date(x.date)),
        t(x.id),
        t(x.fisher.name),
        t(l.commodity.name),
        t(l.weighings.map(formatNumber).join(' + ')),
        i(l.count),
        d(l.kg),
        i(l.price),
        i(l.subtotal),
        t(l.flagged ? 'Ya' : ''),
      ]);
    }
  }

  // 4. Pengiriman ke pabrik.
  final kirim = sheet(
    'Pengiriman',
    [
      'Tanggal',
      'No Surat Jalan',
      'Sopir',
      'Tujuan',
      'Barang',
      'Berat (kg)',
      'Harga pabrik/kg',
      'Uang dari pabrik',
    ],
    [12, 15, 15, 24, 22, 11, 16, 17],
  );
  for (final s in ships) {
    for (final l in s.lines) {
      kirim.appendRow([
        t(date(s.date)),
        t(s.id),
        t(s.driver),
        t(s.factory),
        t(l.commodity.name),
        d(l.kg),
        i(l.factoryPrice),
        i(l.revenue),
      ]);
    }
  }
  totalRow(kirim, [
    t('TOTAL'),
    null,
    null,
    null,
    null,
    d(ships.fold(0.0, (a, s) => a + s.totalKg)),
    null,
    i(ships.fold(0, (a, s) => a + s.revenue)),
  ]);

  // 5. Mutasi tabungan.
  final tab = sheet(
    'Mutasi Tabungan',
    [
      'Tanggal',
      'Jam',
      'Nelayan',
      'Jenis',
      'Jumlah',
      'Saldo setelah',
      'Keterangan',
    ],
    [12, 8, 20, 12, 14, 15, 24],
  );
  for (final e in entries) {
    tab.appendRow([
      t(date(e.date)),
      t(formatTime(e.date)),
      t(e.fisher.name),
      t(e.type == LedgerType.deposit ? 'Setor' : 'Tarik'),
      i(e.type == LedgerType.deposit ? e.amount : -e.amount),
      i(e.balanceAfter),
      t(e.note),
    ]);
  }

  // 6. Saldo tabungan nelayan saat ini.
  final saldo = sheet(
    'Saldo Nelayan',
    ['Nelayan', 'Perahu', 'No HP', 'Saldo tabungan'],
    [20, 20, 16, 16],
  );
  for (final f in fishers) {
    saldo.appendRow([t(f.name), t(f.boat), t(f.phone), i(f.savings)]);
  }
  totalRow(saldo, [
    t('TOTAL'),
    null,
    null,
    i(fishers.fold(0, (a, f) => a + f.savings)),
  ]);

  excel
    ..setDefaultSheet('Rekap Harian')
    ..delete('Sheet1');
  return Uint8List.fromList(excel.encode()!);
}
