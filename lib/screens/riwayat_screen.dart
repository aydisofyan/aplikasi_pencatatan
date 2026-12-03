import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/excel_export_sheet.dart';
import '../widgets/nota_actions.dart';
import '../widgets/wa_preview_sheet.dart';
import 'nota_page.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dated = _tab == 0
        ? ([
            for (final t in [...app.inbounds, ...app.voidedInbounds])
              (date: t.date, child: _InboundTile(tx: t)),
          ]..sort((a, b) => b.date.compareTo(a.date)))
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
            onPressed: () => showExcelExport(context),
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
    final cs = Theme.of(context).colorScheme;
    final voided = tx.isVoided;
    final source = AppScope.read(context).correctionSource(tx);
    return Opacity(
      opacity: voided ? 0.6 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          leading: FisherAvatar(tx.fisher, radius: 20),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  tx.fisher.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: voided ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (voided) ...[
                const SizedBox(width: 6),
                Pill(
                  'Dibatalkan',
                  background: status.dangerContainer,
                  foreground: status.onDangerContainer,
                ),
              ] else if (source != null) ...[
                const SizedBox(width: 6),
                Pill(
                  'Koreksi',
                  background: status.warningContainer,
                  foreground: status.onWarningContainer,
                ),
              ],
            ],
          ),
          subtitle: Text(
            voided
                ? '${tx.id} · ${tx.voidReason}'
                      '${tx.replacedBy == null ? '' : ' → ${tx.replacedBy}'}'
                : '${formatTime(tx.date)} · ${tx.weighCount}x timbang · ${formatKg(tx.totalKg)}',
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
            if (voided)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Dibatalkan ${formatDateTime(tx.voidedAt!)} · ${tx.voidReason}'
                  '${tx.replacedBy == null ? '' : '. Diganti nota ${tx.replacedBy}.'}',
                  style: TextStyle(color: cs.error, fontSize: 13),
                ),
              )
            else ...[
              if (source != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Koreksi dari nota ${source.id} (dibatalkan)',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute(builder: (_) => NotaPage(tx: tx))),
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: const Text('Lihat & kirim nota'),
                  ),
                  const Spacer(),
                  NotaMenuButton(tx: tx),
                ],
              ),
            ],
          ],
        ),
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
