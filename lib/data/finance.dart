import '../format.dart';
import '../models.dart';

/// Rentang laporan keuangan.
enum FinancePeriod { day, month, year }

/// Ringkasan keuangan satu rentang waktu. Margin mengikuti konsep:
/// uang dari pabrik − uang yang dibayarkan ke nelayan.
class FinanceSummary {
  final int revenue; // Uang dari pabrik
  final int purchase; // Dibayar ke nelayan
  final double kgIn;
  final double kgOut;
  final int notaCount;
  final int weighCount;
  final int savingsIn;
  final int savingsOut;

  const FinanceSummary({
    this.revenue = 0,
    this.purchase = 0,
    this.kgIn = 0,
    this.kgOut = 0,
    this.notaCount = 0,
    this.weighCount = 0,
    this.savingsIn = 0,
    this.savingsOut = 0,
  });

  int get margin => revenue - purchase;
  bool get isEmpty => notaCount == 0 && revenue == 0;
}

/// Satu batang grafik progres (satu hari atau satu bulan).
class FinanceBucket {
  final DateTime start;
  final String label; // Label sumbu, mis. "12" atau "Jan"
  final String title; // Label lengkap, mis. "12 Nov 2026"
  final FinanceSummary summary;

  const FinanceBucket(this.start, this.label, this.title, this.summary);
}

/// Rincian per komoditas dalam satu rentang.
class CommodityFinance {
  final Commodity commodity;
  final double kg;
  final int purchase;

  const CommodityFinance(this.commodity, this.kg, this.purchase);

  int get avgPrice => kg <= 0 ? 0 : (purchase / kg).round();
}

/// Rincian per nelayan dalam satu rentang.
class FisherFinance {
  final Fisher fisher;
  final double kg;
  final int total;
  final int notaCount;

  const FisherFinance(this.fisher, this.kg, this.total, this.notaCount);
}

const _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Perhitungan keuangan dari daftar transaksi (tanpa ketergantungan UI).
class FinanceCalculator {
  final List<InboundTx> inbounds;
  final List<Shipment> shipments;
  final List<SavingsEntry> ledger;

  const FinanceCalculator({
    required this.inbounds,
    required this.shipments,
    required this.ledger,
  });

  /// Awal rentang yang memuat [anchor].
  static DateTime startOf(FinancePeriod p, DateTime anchor) => switch (p) {
    FinancePeriod.day => DateTime(anchor.year, anchor.month, anchor.day),
    FinancePeriod.month => DateTime(anchor.year, anchor.month),
    FinancePeriod.year => DateTime(anchor.year),
  };

  /// Awal rentang sesudah (atau sebelum, bila [step] negatif) [start].
  static DateTime shift(FinancePeriod p, DateTime start, int step) =>
      switch (p) {
        FinancePeriod.day => DateTime(
          start.year,
          start.month,
          start.day + step,
        ),
        FinancePeriod.month => DateTime(start.year, start.month + step),
        FinancePeriod.year => DateTime(start.year + step),
      };

  static String labelOf(FinancePeriod p, DateTime start) => switch (p) {
    FinancePeriod.day => formatDateLong(start),
    FinancePeriod.month => '${_monthNames[start.month - 1]} ${start.year}',
    FinancePeriod.year => 'Tahun ${start.year}',
  };

  static String monthName(int month) => _monthNames[month - 1];

  /// Ringkasan untuk [from] ≤ tanggal < [to].
  FinanceSummary summarize(DateTime from, DateTime to) {
    bool inRange(DateTime d) => !d.isBefore(from) && d.isBefore(to);
    var revenue = 0, purchase = 0, nota = 0, weigh = 0;
    var savingsIn = 0, savingsOut = 0;
    var kgIn = 0.0, kgOut = 0.0;
    for (final t in inbounds) {
      if (!inRange(t.date)) continue;
      purchase += t.total;
      kgIn += t.totalKg;
      nota++;
      weigh += t.weighCount;
    }
    for (final s in shipments) {
      if (!inRange(s.date)) continue;
      revenue += s.revenue;
      kgOut += s.totalKg;
    }
    for (final e in ledger) {
      if (!inRange(e.date) || e.note == 'Saldo awal') continue;
      if (e.type == LedgerType.deposit) {
        savingsIn += e.amount;
      } else {
        savingsOut += e.amount;
      }
    }
    return FinanceSummary(
      revenue: revenue,
      purchase: purchase,
      kgIn: kgIn,
      kgOut: kgOut,
      notaCount: nota,
      weighCount: weigh,
      savingsIn: savingsIn,
      savingsOut: savingsOut,
    );
  }

  FinanceSummary summarizePeriod(FinancePeriod p, DateTime start) =>
      summarize(start, shift(p, start, 1));

  /// Batang progres: 7 hari terakhir (mode hari), tiap hari dalam bulan,
  /// atau tiap bulan dalam tahun.
  List<FinanceBucket> buckets(FinancePeriod p, DateTime start) {
    switch (p) {
      case FinancePeriod.day:
        return [
          for (var i = 6; i >= 0; i--)
            _dayBucket(DateTime(start.year, start.month, start.day - i)),
        ];
      case FinancePeriod.month:
        final days = DateTime(start.year, start.month + 1, 0).day;
        return [
          for (var d = 1; d <= days; d++)
            _dayBucket(DateTime(start.year, start.month, d)),
        ];
      case FinancePeriod.year:
        return [
          for (var m = 1; m <= 12; m++)
            FinanceBucket(
              DateTime(start.year, m),
              _monthNames[m - 1].substring(0, 3),
              '${_monthNames[m - 1]} ${start.year}',
              summarize(DateTime(start.year, m), DateTime(start.year, m + 1)),
            ),
        ];
    }
  }

  FinanceBucket _dayBucket(DateTime day) => FinanceBucket(
    day,
    '${day.day}',
    formatDateLong(day),
    summarize(day, DateTime(day.year, day.month, day.day + 1)),
  );

  /// Pembelian per komoditas, terbesar dulu.
  List<CommodityFinance> byCommodity(DateTime from, DateTime to) {
    final kg = <String, double>{};
    final rp = <String, int>{};
    final ref = <String, Commodity>{};
    for (final t in inbounds) {
      if (t.date.isBefore(from) || !t.date.isBefore(to)) continue;
      for (final l in t.lines) {
        final id = l.commodity.id;
        ref[id] = l.commodity;
        kg[id] = (kg[id] ?? 0) + l.kg;
        rp[id] = (rp[id] ?? 0) + l.subtotal;
      }
    }
    return [
      for (final id in ref.keys) CommodityFinance(ref[id]!, kg[id]!, rp[id]!),
    ]..sort((a, b) => b.purchase.compareTo(a.purchase));
  }

  /// Nelayan dengan setoran terbesar.
  List<FisherFinance> topFishers(DateTime from, DateTime to) {
    final map = <Fisher, (double, int, int)>{};
    for (final t in inbounds) {
      if (t.date.isBefore(from) || !t.date.isBefore(to)) continue;
      final cur = map[t.fisher] ?? (0.0, 0, 0);
      map[t.fisher] = (cur.$1 + t.totalKg, cur.$2 + t.total, cur.$3 + 1);
    }
    return [
      for (final e in map.entries)
        FisherFinance(e.key, e.value.$1, e.value.$2, e.value.$3),
    ]..sort((a, b) => b.total.compareTo(a.total));
  }
}
