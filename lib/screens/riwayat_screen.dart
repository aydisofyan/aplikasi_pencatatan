import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/excel_export.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/wa_preview_sheet.dart';
import 'nota_page.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  int _tab = 0;

  /// Pilih periode, lalu bagikan laporan .xlsx (WA, Drive, email, dll).
  Future<void> _exportExcel() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final periods = <(String, DateTime?)>[
      ('Hari ini', today),
      ('7 hari terakhir', today.subtract(const Duration(days: 6))),
      ('Bulan ini', DateTime(now.year, now.month)),
      ('Semua data', null),
    ];
    final picked = await showModalBottomSheet<(String, DateTime?)>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Ekspor laporan Excel',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Berisi rekap harian & margin, nota setoran, rincian timbang, '
                'pengiriman, dan tabungan nelayan.',
              ),
            ),
            for (final p in periods)
              ListTile(
                leading: const Icon(Icons.date_range_rounded),
                title: Text(p.$1),
                onTap: () => Navigator.pop(context, p),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = buildExcelReport(
        inbounds: app.inbounds,
        shipments: app.shipments,
        ledger: app.ledger,
        fishers: app.fishers,
        from: picked.$2,
      );
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}';
      final name = 'Laporan_Pengepul_$stamp.xlsx';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: name,
              mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
          fileNameOverrides: [name],
          subject: 'Laporan pengepul (${picked.$1})',
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal membuat laporan Excel: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dated = _tab == 0
        ? [
            for (final t in app.inbounds)
              (date: t.date, child: _InboundTile(tx: t)),
          ]
        : [
            for (final s in app.shipments)
              (date: s.date, child: _ShipmentTile(s: s)),
          ];

    final children = <Widget>[];
    DateTime? last;
    for (final d in dated) {
      if (last == null || !isSameDay(last, d.date)) {
        children.add(SectionHeader(relativeDay(d.date)));
        last = d.date;
      }
      children
        ..add(d.child)
        ..add(const SizedBox(height: 8));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          FilledButton.tonalIcon(
            onPressed: _exportExcel,
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontFamily: appFont,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.table_view_rounded, size: 18),
            label: const Text('Excel'),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.south_west_rounded),
                label: Text('Masuk (nelayan)'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.north_east_rounded),
                label: Text('Keluar (pabrik)'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          if (dated.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'Belum ada riwayat',
              message: 'Transaksi yang disimpan akan muncul di sini.',
            ),
          ...children,
        ],
      ),
    );
  }
}

class _InboundTile extends StatelessWidget {
  final InboundTx tx;

  const _InboundTile({required this.tx});

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: FisherAvatar(tx.fisher, radius: 20),
        title: Text(
          tx.fisher.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${formatTime(tx.date)} · ${tx.weighCount}x timbang · ${formatKg(tx.totalKg)}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatRupiah(tx.total),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: tabular,
              ),
            ),
            if (tx.savingsDeposit > 0)
              Text(
                '+${formatRupiahShort(tx.savingsDeposit)} tabungan',
                style: TextStyle(
                  fontSize: 12,
                  color: status.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          const Divider(),
          for (final l in tx.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  if (l.flagged)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                        message: 'Ditandai deteksi anomali',
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 18,
                          color: status.warning,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      '${l.commodity.name} · ${l.count}x = ${formatKg(l.kg)} × ${formatRupiah(l.price)}',
                    ),
                  ),
                  Text(
                    formatRupiah(l.subtotal),
                    style: const TextStyle(fontFeatures: tabular),
                  ),
                ],
              ),
            ),
          const Divider(),
          InfoRow('Masuk tabungan', formatRupiah(tx.savingsDeposit)),
          InfoRow('Tunai diterima', formatRupiah(tx.cash), emphasize: true),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => NotaPage(tx: tx))),
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Lihat & kirim nota'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShipmentTile extends StatelessWidget {
  final Shipment s;

  const _ShipmentTile({required this.s});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.read(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final dayRevenue = app.revenueOn(s.date);
    final dayPaid = app.purchaseOn(s.date);
    final dayMargin = dayRevenue - dayPaid;
    final good = dayMargin >= 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        leading: CircleAvatar(
          radius: 20,
          backgroundColor: cs.secondaryContainer,
          child: Icon(
            Icons.local_shipping_rounded,
            color: cs.onSecondaryContainer,
            size: 20,
          ),
        ),
        title: Text(
          s.factory,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${formatTime(s.date)} · ${s.driver} · ${formatKg(s.totalKg)}',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatRupiahShort(s.revenue),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontFeatures: tabular,
              ),
            ),
            Text(
              '${good ? '+' : ''}${formatRupiahShort(dayMargin)} margin hari itu',
              style: TextStyle(
                fontSize: 12,
                color: good ? status.success : cs.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          const Divider(),
          for (final l in s.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${l.commodity.name} · ${formatKg(l.kg)} × ${formatRupiah(l.factoryPrice)}',
                    ),
                  ),
                  Text(
                    formatRupiah(l.revenue),
                    style: const TextStyle(fontFeatures: tabular),
                  ),
                ],
              ),
            ),
          const Divider(),
          InfoRow('Uang dari pabrik (kiriman ini)', formatRupiah(s.revenue)),
          if (dayRevenue != s.revenue)
            InfoRow('Total uang pabrik hari itu', formatRupiah(dayRevenue)),
          InfoRow('Dibayar ke nelayan hari itu', '− ${formatRupiah(dayPaid)}'),
          InfoRow(
            'Margin hari itu',
            formatRupiah(dayMargin),
            emphasize: true,
            valueColor: good ? status.success : cs.error,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => showWhatsAppPreview(
                context,
                recipient: '${s.driver} (sopir) & ${s.factory}',
                message: app.shipmentMessage(s),
                sentAt: s.date,
                justSent: false,
              ),
              icon: const Icon(Icons.description_rounded),
              label: const Text('Lihat surat jalan'),
            ),
          ),
        ],
      ),
    );
  }
}
