import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/day_bar.dart';
import 'backup_screen.dart';
import 'keuangan_screen.dart';
import 'profil_screen.dart';

class BerandaScreen extends StatelessWidget {
  final ValueChanged<int> onNavigate;

  const BerandaScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final status = context.status;
    final now = DateTime.now();
    final maxStock = app.commodities
        .map(app.stockOf)
        .fold<double>(1, (a, b) => b > a ? b : a);
    final topSavers = [...app.fishers]
      ..sort((a, b) => b.savings.compareTo(a.savings));
    void openFinance() =>
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const KeuanganScreen()));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            // Header: logo, sapaan, tombol tema
            Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: status.heroGradient,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.sailing_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting(now),
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        app.profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: theme.brightness == Brightness.dark
                      ? 'Ganti ke mode terang'
                      : 'Ganti ke mode gelap',
                  style: IconButton.styleFrom(
                    backgroundColor: cs.surface,
                    side: BorderSide(color: cs.outlineVariant),
                  ),
                  onPressed: () => app.toggleTheme(theme.brightness),
                  icon: Icon(
                    theme.brightness == Brightness.dark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                  ),
                ),
                const SizedBox(width: 6),
                Semantics(
                  button: true,
                  label: 'Profil',
                  child: Tooltip(
                    message: 'Profil',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ProfilScreen()),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          const ProfileAvatar(size: 46),
                          if (app.hasPin)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: status.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: theme.scaffoldBackgroundColor,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.lock_rounded,
                                  size: 10,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const DayBar(),
            const SizedBox(height: 14),
            _HeroCard(app: app, onTap: openFinance),
            const SizedBox(height: 16),

            // Menu cepat bergaya e-wallet
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    for (final a in [
                      (
                        Icons.scale_rounded,
                        'Timbang',
                        AppColors.ocean,
                        () => onNavigate(1),
                      ),
                      (
                        Icons.local_shipping_rounded,
                        'Kirim',
                        const Color(0xFF0891B2),
                        () => onNavigate(2),
                      ),
                      (
                        Icons.insights_rounded,
                        'Keuangan',
                        const Color(0xFF7C3AED),
                        openFinance,
                      ),
                      (
                        Icons.savings_rounded,
                        'Tabungan',
                        const Color(0xFF16A34A),
                        () => onNavigate(3),
                      ),
                    ])
                      Expanded(
                        child: QuickAction(
                          icon: a.$1,
                          label: a.$2,
                          color: a.$3,
                          onTap: a.$4,
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (backupOverdue(app)) ...[
              const SizedBox(height: 12),
              Material(
                color: status.warningContainer,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const BackupScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off_rounded,
                          color: status.onWarningContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            app.lastBackupAt == null
                                ? 'Data belum pernah dibackup'
                                : 'Sudah lebih dari seminggu belum backup',
                            style: TextStyle(
                              color: status.onWarningContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          'Backup',
                          style: TextStyle(
                            color: status.onWarningContainer,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: status.onWarningContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            SectionHeader(
              'Stok gudang',
              trailing: Pill(
                formatKg(app.totalStockKg),
                background: cs.primaryContainer,
                foreground: cs.onPrimaryContainer,
                icon: Icons.inventory_2_rounded,
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    for (final c in app.commodities.where(
                      (c) => c.active || app.stockOf(c) > 0,
                    ))
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        child: Row(
                          children: [
                            CommodityIcon(c, size: 42),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          c.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        formatKg(app.stockOf(c)),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: tabular,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: app.stockOf(c) / maxStock,
                                      minHeight: 7,
                                      color: c.category == 'Teri'
                                          ? const Color(0xFF8B5CF6)
                                          : cs.primary,
                                      semanticsLabel: 'Stok ${c.name}',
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

            SectionHeader(
              'Tabungan nelayan',
              trailing: TextButton(
                onPressed: () => onNavigate(3),
                child: const Text('Lihat semua'),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: status.successContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.savings_rounded,
                            color: status.success,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formatRupiah(app.totalSavings),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: status.success,
                                  fontFeatures: tabular,
                                ),
                              ),
                              Text(
                                'Total saldo ${app.fishers.length} nelayan · bebas kasbon',
                                style: TextStyle(
                                  color: cs.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 6),
                    for (final f in topSavers.take(3))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            FisherAvatar(f, radius: 18),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                f.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(
                              formatRupiah(f.savings),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            SectionHeader(
              'Aktivitas terbaru',
              trailing: TextButton(
                onPressed: () => onNavigate(4),
                child: const Text('Riwayat'),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _RecentActivity(app: app),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  final AppState app;
  final VoidCallback onTap;

  const _HeroCard({required this.app, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    final on = status.onHero;
    final muted = on.withValues(alpha: 0.8);
    final count = app.dayInbounds.length;
    final hasShipment = app.dayShipments.isNotEmpty;
    final day = dayPhrase(app.workDay);

    Widget stat(IconData icon, String label, String value, {Color? color}) =>
        Expanded(
          child: GlassBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 16, color: color ?? muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 12),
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
                      color: color ?? on,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      fontFeatures: tabular,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

    return GradientCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.payments_rounded, size: 18, color: muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pembelian dari nelayan $day',
                  style: TextStyle(color: muted, fontSize: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(app.dayPurchase),
              style: TextStyle(
                color: on,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                fontFeatures: tabular,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final t in ['$count nota', '${formatKg(app.dayKg)} masuk'])
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    t,
                    style: TextStyle(
                      color: on,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              stat(
                Icons.trending_up_rounded,
                'Margin $day',
                hasShipment ? formatRupiahShort(app.dayMargin) : 'Belum kirim',
                color: hasShipment ? const Color(0xFF86EFAC) : null,
              ),
              const SizedBox(width: 10),
              stat(
                Icons.savings_rounded,
                'Tabungan',
                formatRupiahShort(app.dayDeposits),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.insights_rounded, size: 20, color: status.hero),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lihat keuangan harian, bulanan & tahunan',
                        style: TextStyle(
                          color: status.hero,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: status.hero),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentActivity extends StatelessWidget {
  final AppState app;

  const _RecentActivity({required this.app});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final items = <({DateTime date, Widget tile})>[
      for (final t in app.inbounds.take(4))
        (
          date: t.date,
          tile: ListTile(
            leading: FisherAvatar(t.fisher, radius: 21),
            title: Text(t.fisher.name),
            subtitle: Text(
              'Setor ${formatKg(t.totalKg)} · ${relativeDay(t.date)} ${formatTime(t.date)}',
            ),
            trailing: Text(
              '−${formatRupiahShort(t.total)}',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontFeatures: tabular,
              ),
            ),
          ),
        ),
      for (final s in app.shipments.take(2))
        (
          date: s.date,
          tile: ListTile(
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                Icons.local_shipping_rounded,
                color: cs.onSecondaryContainer,
                size: 21,
              ),
            ),
            title: Text(s.factory),
            subtitle: Text(
              'Kirim ${formatKg(s.totalKg)} · ${relativeDay(s.date)} ${formatTime(s.date)}',
            ),
            trailing: Text(
              '+${formatRupiahShort(s.revenue)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: status.success,
                fontFeatures: tabular,
              ),
            ),
          ),
        ),
    ]..sort((a, b) => b.date.compareTo(a.date));

    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.inbox_rounded,
        title: 'Belum ada aktivitas',
        message: 'Setoran dan pengiriman akan muncul di sini.',
      );
    }
    return Column(children: [for (final i in items.take(4)) i.tile]);
  }
}
