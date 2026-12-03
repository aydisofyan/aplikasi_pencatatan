import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/data/excel_export.dart';
import 'package:pos_pengepul/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<AppDatabase> openMemoryDb() =>
      AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  test('data tetap ada setelah aplikasi dibuka ulang', () async {
    final db = await openMemoryDb();
    final first = await AppState.open(db, demo: true);
    expect(first.fishers, hasLength(6)); // database kosong → diisi data contoh

    final budi = first.fishers.firstWhere((f) => f.name == 'Budi Santoso');
    final teri = first.commodities.firstWhere((c) => c.id == 'trN');
    first.setLastPrice(teri, 20000);
    final tx = first.addInbound(
      fisher: budi,
      lines: [
        InboundLine(commodity: teri, weighings: const [36], price: 21000),
        InboundLine(commodity: teri, weighings: const [21], price: 20000),
      ],
      savingsDeposit: 100000,
    );
    first.withdraw(budi, 50000);
    final added = first.addFisher(
      name: 'Pak Baru',
      boat: 'KM Baru',
      phone: '0812',
    );
    await first.flush();

    // "Buka ulang": state baru yang hanya membaca dari database.
    final second = await AppState.open(db, demo: true);
    expect(second.fishers, hasLength(7));
    expect(second.fishers.last.name, added.name);
    expect(second.inbounds.length, first.inbounds.length);

    final saved = second.inbounds.firstWhere((t) => t.id == tx.id);
    expect(saved.total, 1176000);
    expect(saved.lines.map((l) => l.price), [21000, 20000]);
    expect(saved.lines.first.weighings, [36]);
    expect(saved.savingsDeposit, 100000);

    final budi2 = second.fishers.firstWhere((f) => f.id == budi.id);
    expect(budi2.savings, 1400000 + 100000 - 50000);
    expect(second.ledger.first.type, LedgerType.withdrawal);

    expect(second.lastPriceOf(teri), 20000);
    expect(second.stockOf(teri), closeTo(first.stockOf(teri), 0.001));
    expect(second.dayMargin, first.dayMargin);

    // Nomor nota berikutnya tidak bentrok dengan yang sudah tersimpan.
    final next = second.addInbound(
      fisher: budi2,
      lines: [
        InboundLine(commodity: teri, weighings: const [5], price: 20000),
      ],
      savingsDeposit: 0,
    );
    expect(second.inbounds.where((t) => t.id == next.id), hasLength(1));
    await second.flush();
    await db.close();
  });

  test('laporan Excel berisi rekap margin dan rincian timbang', () {
    final app = AppState();
    final bytes = buildExcelReport(
      inbounds: app.inbounds,
      shipments: app.shipments,
      ledger: app.ledger,
      fishers: app.fishers,
    );
    final excel = Excel.decodeBytes(bytes);
    expect(
      excel.tables.keys,
      containsAll([
        'Rekap Harian',
        'Nota Setoran',
        'Rincian Timbang',
        'Pengiriman',
        'Mutasi Tabungan',
        'Saldo Nelayan',
      ]),
    );
    expect(excel.tables.keys, isNot(contains('Sheet1')));

    final rekap = excel.tables['Rekap Harian']!;
    final total = rekap.rows.last;
    expect(total.first!.value.toString(), 'TOTAL');
    final revenue = app.shipments.fold(0, (a, s) => a + s.revenue);
    final purchase = app.inbounds.fold(0, (a, t) => a + t.total);
    expect((total[3]!.value as IntCellValue).value, revenue - purchase);

    final rinci = excel.tables['Rincian Timbang']!;
    final lineCount = app.inbounds.fold(0, (a, t) => a + t.lines.length);
    expect(rinci.maxRows, lineCount + 1); // + baris judul
  });
}
