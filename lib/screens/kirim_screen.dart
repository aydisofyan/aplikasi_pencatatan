import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../services/drive_backup.dart';
import '../widgets/common.dart';
import 'data_master_screen.dart';
import '../widgets/day_bar.dart';
import '../widgets/numpad_sheet.dart';
import '../widgets/wa_preview_sheet.dart';

/// ALUR OUTBOUND: stok gudang → harga pabrik → margin otomatis
/// → surat jalan WA ke sopir/pabrik.
class KirimScreen extends StatefulWidget {
  final VoidCallback onDone;

  const KirimScreen({super.key, required this.onDone});

  @override
  State<KirimScreen> createState() => _KirimScreenState();
}

class _KirimScreenState extends State<KirimScreen> {
  final _kg = <String, double>{};
  final _price = <String, int>{};
  final _skip = <String>{};
  String? _driver;
  String? _factory;

  double _shipKg(AppState app, Commodity c) {
    if (_skip.contains(c.id)) return 0;
    final stock = app.stockOf(c);
    final v = _kg[c.id] ?? stock;
    return v > stock ? stock : v;
  }

  Future<void> _editKg(AppState app, Commodity c) async {
    final stock = app.stockOf(c);
    final v = await showNumpadSheet(
      context,
      title: 'Berat dikirim',
      subtitle: '${c.name} · stok ${formatKg(stock)}',
      initial: _shipKg(app, c),
      check: (v) => v > stock
          ? AnomalyResult(
              AnomalyLevel.critical,
              'Melebihi stok gudang (${formatKg(stock)}).',
            )
          : const AnomalyResult.ok(),
    );
    if (v != null) setState(() => _kg[c.id] = v);
  }

  Future<void> _editPrice(AppState app, Commodity c) async {
    final cost = app.avgCostOf(c);
    final v = await showNumpadSheet(
      context,
      title: 'Harga dari pabrik',
      subtitle: '${c.name} · modal rata-rata ${formatRupiah(cost)}/kg',
      mode: NumpadMode.money,
      initial: _price[c.id]?.toDouble(),
      check: (v) => v < cost
          ? AnomalyResult(
              AnomalyLevel.warning,
              'Di bawah modal ${formatRupiah(cost)}/kg — pengiriman ini akan rugi.',
            )
          : const AnomalyResult.ok(),
      preview: (v) {
        final m = v - cost;
        return 'Margin ${m >= 0 ? '+' : ''}${formatRupiah(m)}/kg';
      },
    );
    if (v != null) setState(() => _price[c.id] = v.round());
  }

  Future<void> _submit(AppState app, List<Commodity> items) async {
    final driver = _driver ?? app.drivers.first;
    final factory = _factory ?? app.factories.first;
    final s = app.addShipment(
      driver: driver,
      factory: factory,
      items: [
        for (final c in items)
          (commodity: c, kg: _shipKg(app, c), price: _price[c.id]!),
      ],
    );
    setState(() {
      _kg.clear();
      _price.clear();
      _skip.clear();
    });
    // Setelah kirim ke pabrik, data hari itu lengkap: backup ke Drive.
    DriveBackupService.instance.autoBackup(app, force: true).ignore();
    await showWhatsAppPreview(
      context,
      recipient: '$driver (sopir) & $factory',
      message: app.shipmentMessage(s),
    );
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final inStock = app.commodities
        .where((c) => app.stockOf(c) > 0.001)
        .toList();
    final shipping = inStock.where((c) => _shipKg(app, c) > 0).toList();
    final unpriced = shipping.where((c) => _price[c.id] == null).length;

    // Rumus konsep: uang dari pabrik − uang dibayar ke nelayan pada hari
    // kerja yang dipilih.
    final now = app.workDay;
    final day = dayPhrase(now);
    var revenue = 0;
    for (final c in shipping.where((c) => _price[c.id] != null)) {
      revenue += (_shipKg(app, c) * _price[c.id]!).round();
    }
    final earlierRevenue = app.revenueOn(now);
    final paidToday = app.purchaseOn(now);
    final margin = earlierRevenue + revenue - paidToday;

    if (inStock.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kirim ke Pabrik')),
        body: const Center(
          child: EmptyState(
            icon: Icons.warehouse_rounded,
            title: 'Gudang kosong',
            message: 'Semua stok sudah dikirim. Timbang setoran nelayan dulu.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Kirim ke Pabrik')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: DayBar(),
                ),
                Text(
                  'Stok terkumpul ${formatKg(app.totalStockKg)}. Isi harga dari pabrik — margin dihitung otomatis.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const StepLabel(1, 'Barang & harga pabrik'),
                for (final c in inStock) ...[
                  _LineCard(
                    commodity: c,
                    stock: app.stockOf(c),
                    kg: _shipKg(app, c),
                    avgCost: app.avgCostOf(c),
                    price: _price[c.id],
                    included: !_skip.contains(c.id),
                    onToggle: (v) => setState(
                      () => v ? _skip.remove(c.id) : _skip.add(c.id),
                    ),
                    onEditKg: () => _editKg(app, c),
                    onEditPrice: () => _editPrice(app, c),
                  ),
                  const SizedBox(height: 10),
                ],

                const StepLabel(2, 'Sopir & tujuan'),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sopir pikap',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final d in app.drivers)
                              ChoiceChip(
                                label: Text(d),
                                selected: (_driver ?? app.drivers.first) == d,
                                onSelected: (_) => setState(() => _driver = d),
                              ),
                            ActionChip(
                              avatar: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Tambah sopir'),
                              onPressed: () => showNameDialog(
                                context,
                                app,
                                app.drivers,
                                'Tambah sopir',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Pabrik / cold storage',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final f in app.factories)
                              ChoiceChip(
                                label: Text(f),
                                selected:
                                    (_factory ?? app.factories.first) == f,
                                onSelected: (_) => setState(() => _factory = f),
                              ),
                            ActionChip(
                              avatar: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Tambah pabrik'),
                              onPressed: () => showNameDialog(
                                context,
                                app,
                                app.factories,
                                'Tambah pabrik',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Ringkasan margin (sistem cerdas hitung laba)
          Material(
            color: cs.surface,
            elevation: 12,
            shadowColor: Colors.black38,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InfoRow(
                    'Uang dari pabrik (kiriman ini)',
                    formatRupiah(revenue),
                  ),
                  if (earlierRevenue > 0)
                    InfoRow(
                      'Uang pabrik sebelumnya $day',
                      formatRupiah(earlierRevenue),
                    ),
                  InfoRow(
                    'Dibayar ke nelayan $day',
                    '− ${formatRupiah(paidToday)}',
                  ),
                  InfoRow(
                    'Margin $day',
                    formatRupiah(margin),
                    emphasize: true,
                    valueColor: margin >= 0 ? status.success : cs.error,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Uang dari pabrik − uang dibayar ke nelayan $day',
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (app.drivers.isEmpty || app.factories.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Tambahkan sopir dan pabrik tujuan dulu',
                        style: TextStyle(
                          color: status.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else if (unpriced > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '$unpriced komoditas belum diisi harga pabriknya',
                        style: TextStyle(
                          color: status.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          shipping.isNotEmpty &&
                              unpriced == 0 &&
                              app.drivers.isNotEmpty &&
                              app.factories.isNotEmpty
                          ? () => _submit(app, shipping)
                          : null,
                      icon: const Icon(Icons.description_rounded),
                      label: const Text('Buat surat jalan & kirim WA'),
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

class _LineCard extends StatelessWidget {
  final Commodity commodity;
  final double stock;
  final double kg;
  final int avgCost;
  final int? price;
  final bool included;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEditKg;
  final VoidCallback onEditPrice;

  const _LineCard({
    required this.commodity,
    required this.stock,
    required this.kg,
    required this.avgCost,
    required this.price,
    required this.included,
    required this.onToggle,
    required this.onEditKg,
    required this.onEditPrice,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    // Selisih per kg terhadap harga beli — hanya indikator, margin resmi
    // dihitung harian di ringkasan bawah.
    final spread = price == null ? null : price! - avgCost;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CommodityIcon(commodity, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        commodity.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Stok ${formatKg(stock)} · modal ${formatRupiah(avgCost)}/kg',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'Ikut kirim ${commodity.name}',
                  child: Switch(value: included, onChanged: onToggle),
                ),
              ],
            ),
            if (included) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ValueField(
                      label: 'Dikirim',
                      value: formatKg(kg),
                      onTap: onEditKg,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ValueField(
                      label: 'Harga pabrik /kg',
                      value: price == null ? 'Isi harga' : formatRupiah(price!),
                      missing: price == null && kg > 0,
                      onTap: onEditPrice,
                    ),
                  ),
                ],
              ),
              if (spread != null && kg > 0) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Pendapatan ${formatRupiah((price! * kg).round())}',
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    Pill(
                      spread >= 0
                          ? '+${formatRupiah(spread)}/kg'
                          : 'Di bawah harga beli',
                      icon: spread >= 0
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      background: spread >= 0
                          ? status.successContainer
                          : status.dangerContainer,
                      foreground: spread >= 0
                          ? status.onSuccessContainer
                          : status.onDangerContainer,
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
