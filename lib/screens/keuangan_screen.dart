import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/finance.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Ukuran yang bisa ditampilkan di grafik progres.
enum _Metric { margin, purchase, revenue, kg }

extension on _Metric {
  String get label => switch (this) {
    _Metric.margin => 'Margin',
    _Metric.purchase => 'Pembelian',
    _Metric.revenue => 'Pendapatan',
    _Metric.kg => 'Berat',
  };

  double valueOf(FinanceSummary s) => switch (this) {
    _Metric.margin => s.margin.toDouble(),
    _Metric.purchase => s.purchase.toDouble(),
    _Metric.revenue => s.revenue.toDouble(),
    _Metric.kg => s.kgIn,
  };

  String format(double v) => this == _Metric.kg
      ? formatKg(v)
      : (v < 0 ? '−${formatRupiahShort(-v)}' : formatRupiahShort(v));
}

/// Laporan keuangan: margin, pembelian, pendapatan pabrik, berat, dan
/// tabungan per hari, bulan, atau tahun, lengkap dengan grafik progres.
class KeuanganScreen extends StatefulWidget {
  const KeuanganScreen({super.key});

  @override
  State<KeuanganScreen> createState() => _KeuanganScreenState();
}

class _KeuanganScreenState extends State<KeuanganScreen> {
  FinancePeriod _period = FinancePeriod.month;
  DateTime? _start;
  _Metric _metric = _Metric.margin;
  int? _selected;

  DateTime _startFor(AppState app) =>
      _start ?? FinanceCalculator.startOf(_period, app.workDay);

  void _setPeriod(AppState app, FinancePeriod p) => setState(() {
    _start = FinanceCalculator.startOf(p, _startFor(app));
    _period = p;
    _selected = null;
  });

  void _shift(AppState app, int step) => setState(() {
    _start = FinanceCalculator.shift(_period, _startFor(app), step);
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final calc = app.finance;
    final start = _startFor(app);
    final end = FinanceCalculator.shift(_period, start, 1);
    final sum = calc.summarize(start, end);
    final prev = calc.summarizePeriod(
      _period,
      FinanceCalculator.shift(_period, start, -1),
    );
    final buckets = calc.buckets(_period, start);
    final commodities = calc.byCommodity(start, end);
    final fishers = calc.topFishers(start, end);
    final unit = switch (_period) {
      FinancePeriod.day => 'kemarin',
      FinancePeriod.month => 'bulan lalu',
      FinancePeriod.year => 'tahun lalu',
    };
    final isFuture = start.isAfter(DateTime.now());

    // Bar default: periode terakhir yang berisi data.
    final values = [for (final b in buckets) _metric.valueOf(b.summary)];
    var selected = _selected;
    if (selected == null || selected >= buckets.length) {
      selected = buckets.lastIndexWhere((b) => !b.summary.isEmpty);
      if (selected < 0) selected = buckets.length - 1;
    }
    final sel = buckets[selected];

    return Scaffold(
      appBar: AppBar(title: const Text('Keuangan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<FinancePeriod>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: FinancePeriod.day, label: Text('Hari')),
                ButtonSegment(value: FinancePeriod.month, label: Text('Bulan')),
                ButtonSegment(value: FinancePeriod.year, label: Text('Tahun')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => _setPeriod(app, s.first),
            ),
          ),
          const SizedBox(height: 12),
          _PeriodNavigator(
            label: FinanceCalculator.labelOf(_period, start),
            onPrev: () => _shift(app, -1),
            onNext: () => _shift(app, 1),
          ),
          const SizedBox(height: 14),

          // Kartu utama: margin periode ini + perbandingan
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 18,
                      color: status.onHero.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Margin (uang pabrik − bayar nelayan)',
                        style: TextStyle(
                          color: status.onHero.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    sum.margin < 0
                        ? '−${formatRupiah(-sum.margin)}'
                        : formatRupiah(sum.margin),
                    style: TextStyle(
                      color: status.onHero,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      fontFeatures: tabular,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _ChangePill(
                  current: sum.margin,
                  previous: prev.margin,
                  unit: unit,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _HeroStat(
                        icon: Icons.south_west_rounded,
                        label: 'Dari pabrik',
                        value: formatRupiahShort(sum.revenue),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _HeroStat(
                        icon: Icons.north_east_rounded,
                        label: 'Bayar nelayan',
                        value: formatRupiahShort(sum.purchase),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (isFuture)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Periode ini belum berjalan, jadi belum ada data.',
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),

          // Grafik progres
          SectionHeader(switch (_period) {
            FinancePeriod.day => 'Progres 7 hari terakhir',
            FinancePeriod.month => 'Progres per hari',
            FinancePeriod.year => 'Progres per bulan',
          }),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final m in _Metric.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(m.label),
                              selected: _metric == m,
                              onSelected: (_) => setState(() => _metric = m),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Pembacaan nilai batang yang dipilih
                  Text(
                    sel.title,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                  Text(
                    _metric.format(values[selected]),
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontFeatures: tabular),
                  ),
                  const SizedBox(height: 12),
                  _BarChart(
                    values: values,
                    labels: [for (final b in buckets) b.label],
                    titles: [for (final b in buckets) b.title],
                    selected: selected,
                    format: _metric.format,
                    onSelect: (i) => setState(() => _selected = i),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ketuk batang untuk melihat nilainya.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),

          const SectionHeader('Ringkasan'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.75,
            children: [
              _StatTile(
                icon: Icons.scale_rounded,
                color: AppColors.ocean,
                label: 'Berat masuk',
                value: formatKg(sum.kgIn),
              ),
              _StatTile(
                icon: Icons.local_shipping_rounded,
                color: const Color(0xFF0891B2),
                label: 'Berat dikirim',
                value: formatKg(sum.kgOut),
              ),
              _StatTile(
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF7C3AED),
                label: 'Nota · kali timbang',
                value: '${sum.notaCount} · ${sum.weighCount}x',
              ),
              _StatTile(
                icon: Icons.sell_rounded,
                color: const Color(0xFFD97706),
                label: 'Rata-rata harga beli',
                value: sum.kgIn <= 0
                    ? '-'
                    : '${formatRupiahShort(sum.purchase / sum.kgIn)}/kg',
              ),
              _StatTile(
                icon: Icons.savings_rounded,
                color: status.success,
                label: 'Tabungan masuk',
                value: formatRupiahShort(sum.savingsIn),
              ),
              _StatTile(
                icon: Icons.payments_rounded,
                color: cs.error,
                label: 'Tabungan ditarik',
                value: formatRupiahShort(sum.savingsOut),
              ),
            ],
          ),

          const SectionHeader('Pembelian per komoditas'),
          Card(
            child: commodities.isEmpty
                ? const EmptyState(
                    icon: Icons.inventory_2_rounded,
                    title: 'Belum ada pembelian',
                    message:
                        'Setoran nelayan di periode ini akan muncul di sini.',
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        for (final c in commodities)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                CommodityIcon(c.commodity, size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              c.commodity.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            formatRupiahShort(c.purchase),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontFeatures: tabular,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(99),
                                        child: LinearProgressIndicator(
                                          value:
                                              c.purchase /
                                              math.max(1, sum.purchase),
                                          minHeight: 6,
                                          semanticsLabel:
                                              'Porsi ${c.commodity.name}',
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${formatKg(c.kg)} · rata-rata ${formatRupiah(c.avgPrice)}/kg',
                                        style: TextStyle(
                                          color: cs.onSurfaceVariant,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),

          const SectionHeader('Nelayan setoran terbesar'),
          Card(
            child: fishers.isEmpty
                ? const EmptyState(
                    icon: Icons.groups_rounded,
                    title: 'Belum ada setoran',
                    message:
                        'Nelayan yang setor di periode ini muncul di sini.',
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        for (final (i, f) in fishers.take(5).indexed)
                          ListTile(
                            leading: FisherAvatar(f.fisher, radius: 20),
                            title: Text('${i + 1}. ${f.fisher.name}'),
                            subtitle: Text(
                              '${f.notaCount} nota · ${formatKg(f.kg)}',
                            ),
                            trailing: Text(
                              formatRupiahShort(f.total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontFeatures: tabular,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PeriodNavigator extends StatelessWidget {
  final String label;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _PeriodNavigator({
    required this.label,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget arrow(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      style: IconButton.styleFrom(backgroundColor: cs.surfaceContainerHighest),
      icon: Icon(icon),
    );
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          arrow(Icons.chevron_left_rounded, 'Periode sebelumnya', onPrev),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
          arrow(Icons.chevron_right_rounded, 'Periode berikutnya', onNext),
        ],
      ),
    );
  }
}

/// Lencana naik/turun dibanding periode sebelumnya (ikon + teks, bukan
/// warna saja).
class _ChangePill extends StatelessWidget {
  final int current;
  final int previous;
  final String unit;

  const _ChangePill({
    required this.current,
    required this.previous,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final diff = current - previous;
    final up = diff >= 0;
    final pct = previous == 0 ? null : (diff / previous.abs() * 100).round();
    final text = previous == 0 && current == 0
        ? 'Belum ada data $unit'
        : '${up ? 'Naik' : 'Turun'} ${formatRupiahShort(diff.abs())}'
              '${pct == null ? '' : ' (${pct.abs()}%)'} dari $unit';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 16,
            color: up ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HeroStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final on = context.status.onHero;
    return GlassBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: on.withValues(alpha: 0.8)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: on.withValues(alpha: 0.8),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: on,
                fontWeight: FontWeight.w800,
                fontSize: 16,
                fontFeatures: tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: dark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  fontFeatures: tabular,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grafik batang satu seri. Nilai negatif (margin rugi) digambar ke bawah
/// garis nol dengan warna kedua; batang terpilih ditandai dan nilainya
/// dibacakan di atas grafik.
class _BarChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final List<String> titles;
  final int selected;
  final String Function(double) format;
  final ValueChanged<int> onSelect;

  const _BarChart({
    required this.values,
    required this.labels,
    required this.titles,
    required this.selected,
    required this.format,
    required this.onSelect,
  });

  static const _height = 170.0;
  static const _negative = Color(0xFFEA580C);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxV = values.fold<double>(0, math.max);
    final minV = values.fold<double>(0, math.min);
    final span = (maxV - minV) <= 0 ? 1.0 : maxV - minV;
    final zeroY = _height * (maxV / span); // jarak garis nol dari atas
    final n = values.length;
    // Tampilkan sebagian label sumbu agar tidak bertumpuk.
    final every = n > 12 ? 5 : 1;

    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / n;
        final barW = math.max(3.0, math.min(22.0, slot - 2));
        void hit(Offset p) => onSelect((p.dx / slot).floor().clamp(0, n - 1));
        return Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => hit(d.localPosition),
              onHorizontalDragUpdate: (d) => hit(d.localPosition),
              child: SizedBox(
                height: _height,
                width: box.maxWidth,
                child: Stack(
                  children: [
                    // Garis bantu tipis (atas, nol, bawah)
                    for (final y in {0.0, zeroY, _height})
                      Positioned(
                        left: 0,
                        right: 0,
                        top: y.clamp(0, _height - 1),
                        child: Container(
                          height: 1,
                          color: y == zeroY
                              ? cs.onSurfaceVariant.withValues(alpha: 0.5)
                              : cs.outlineVariant,
                        ),
                      ),
                    if (maxV > 0)
                      Positioned(
                        right: 0,
                        top: 2,
                        child: Text(
                          format(maxV),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (minV < 0)
                      Positioned(
                        right: 0,
                        bottom: 2,
                        child: Text(
                          format(minV),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    for (var i = 0; i < n; i++)
                      if (values[i] != 0)
                        Positioned(
                          left: slot * i + (slot - barW) / 2,
                          width: barW,
                          top: values[i] > 0
                              ? zeroY - _height * values[i] / span
                              : zeroY + 1,
                          height: math.max(2, _height * values[i].abs() / span),
                          child: Semantics(
                            label: '${titles[i]}: ${format(values[i])}',
                            child: Container(
                              decoration: BoxDecoration(
                                color: (values[i] > 0 ? cs.primary : _negative)
                                    .withValues(
                                      alpha: i == selected ? 1 : 0.45,
                                    ),
                                borderRadius: values[i] > 0
                                    ? const BorderRadius.vertical(
                                        top: Radius.circular(4),
                                      )
                                    : const BorderRadius.vertical(
                                        bottom: Radius.circular(4),
                                      ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 16,
              child: Stack(
                children: [
                  for (var i = 0; i < n; i++)
                    if (i % every == 0 || i == selected)
                      Positioned(
                        left: slot * i,
                        width: slot,
                        top: 0,
                        bottom: 0,
                        child: OverflowBox(
                          maxWidth: 40,
                          child: Text(
                            labels[i],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: i == selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: i == selected
                                  ? cs.onSurface
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
