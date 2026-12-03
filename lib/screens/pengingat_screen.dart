import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/reminders.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'backup_screen.dart';
import 'keamanan_screen.dart';
import 'profil_screen.dart';

/// Tombol lonceng dengan jumlah pengingat aktif.
class ReminderBell extends StatelessWidget {
  final ValueChanged<int>? onNavigate;

  const ReminderBell({super.key, this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final reminders = app.remindersAt(DateTime.now());
    final urgent = reminders.any((r) => r.level != ReminderLevel.info);
    return IconButton.filledTonal(
      tooltip: reminders.isEmpty
          ? 'Pengingat'
          : 'Pengingat (${reminders.length})',
      style: IconButton.styleFrom(
        backgroundColor: cs.surface,
        side: BorderSide(color: cs.outlineVariant),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PengingatScreen(onNavigate: onNavigate),
        ),
      ),
      icon: Badge(
        isLabelVisible: reminders.isNotEmpty,
        backgroundColor: urgent ? cs.error : cs.primary,
        label: Text('${reminders.length}'),
        child: Icon(
          reminders.isEmpty
              ? Icons.notifications_none_rounded
              : Icons.notifications_active_rounded,
        ),
      ),
    );
  }
}

/// Daftar pengingat otomatis dan pengaturan notifikasi di HP.
class PengingatScreen extends StatelessWidget {
  /// Pindah tab di layar utama (2 = Kirim, 4 = Riwayat).
  final ValueChanged<int>? onNavigate;

  const PengingatScreen({super.key, this.onNavigate});

  void _open(BuildContext context, AppState app, Reminder r) {
    final nav = Navigator.of(context);
    void push(Widget page) => nav.push(MaterialPageRoute(builder: (_) => page));
    switch (r.target) {
      case ReminderTarget.kirim:
      case ReminderTarget.riwayat:
        nav.popUntil((route) => route.isFirst);
        onNavigate?.call(r.target == ReminderTarget.kirim ? 2 : 4);
      case ReminderTarget.backup:
        push(const BackupScreen());
      case ReminderTarget.pin:
        push(const KeamananScreen());
      case ReminderTarget.profil:
        push(const ProfilUsahaPage());
      case ReminderTarget.today:
        app.setWorkDay(DateTime.now());
    }
  }

  Future<void> _toggleShip(BuildContext context, AppState app, bool on) async {
    if (!on) {
      app.setShipNotify(null);
      await NotificationService.instance.apply(app);
      return;
    }
    final t = await showTimePicker(
      context: context,
      initialTime: app.shipNotifyAt ?? const TimeOfDay(hour: 16, minute: 0),
      helpText: 'Jam pengingat kirim ke pabrik',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (t == null || !context.mounted) return;
    if (!await _permission(context)) return;
    app.setShipNotify(t);
    await NotificationService.instance.apply(app);
  }

  Future<void> _toggleBackup(
    BuildContext context,
    AppState app,
    bool on,
  ) async {
    if (on && !await _permission(context)) return;
    app.setBackupNotify(on);
    await NotificationService.instance.apply(app);
  }

  Future<bool> _permission(BuildContext context) async {
    final ok = await NotificationService.instance.requestPermission();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin notifikasi ditolak. Aktifkan lewat Pengaturan HP → '
            'Aplikasi → pos_pengepul → Notifikasi.',
          ),
        ),
      );
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final reminders = app.remindersAt(DateTime.now());
    final ship = app.shipNotifyAt;

    (Color, Color) colors(ReminderLevel l) => switch (l) {
      ReminderLevel.urgent => (
        status.dangerContainer,
        status.onDangerContainer,
      ),
      ReminderLevel.warning => (
        status.warningContainer,
        status.onWarningContainer,
      ),
      ReminderLevel.info => (cs.surfaceContainerHighest, cs.onSurface),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          if (reminders.isEmpty)
            EmptyState(
              icon: Icons.check_circle_rounded,
              title: 'Semua beres',
              message: app.dismissedReminders.isEmpty
                  ? 'Tidak ada yang perlu diingatkan saat ini.'
                  : 'Pengingat yang ditutup tidak ditampilkan.',
            ),
          for (final r in reminders) ...[
            Builder(
              builder: (context) {
                final (bg, fg) = colors(r.level);
                return Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 8),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(r.icon, color: fg),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: TextStyle(
                                    color: fg,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  r.message,
                                  style: TextStyle(color: fg, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup pengingat',
                            onPressed: () => app.dismissReminder(r.key),
                            icon: Icon(Icons.close_rounded, color: fg),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          style: TextButton.styleFrom(foregroundColor: fg),
                          onPressed: () => _open(context, app, r),
                          child: Text('${r.action} →'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
          if (app.dismissedReminders.isNotEmpty)
            Center(
              child: TextButton.icon(
                onPressed: app.restoreReminders,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Tampilkan lagi yang ditutup'),
              ),
            ),

          const SectionHeader('Notifikasi di HP'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.local_shipping_rounded),
                  title: const Text('Pengingat kirim ke pabrik'),
                  subtitle: Text(
                    ship == null
                        ? 'Mati'
                        : 'Setiap hari jam ${ship.format(context)}',
                  ),
                  value: ship != null,
                  onChanged: NotificationService.supported
                      ? (v) => _toggleShip(context, app, v)
                      : null,
                ),
                if (ship != null && NotificationService.supported)
                  ListTile(
                    leading: const SizedBox(width: 24),
                    title: const Text('Ubah jam'),
                    trailing: const Icon(Icons.schedule_rounded),
                    onTap: () => _toggleShip(context, app, true),
                  ),
                const Divider(indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(Icons.cloud_upload_rounded),
                  title: const Text('Pengingat backup mingguan'),
                  subtitle: const Text('Setiap Minggu jam 19.00'),
                  value: app.backupNotify,
                  onChanged: NotificationService.supported
                      ? (v) => _toggleBackup(context, app, v)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            NotificationService.supported
                ? 'Notifikasi tetap muncul walaupun aplikasi sedang ditutup.'
                : 'Notifikasi terjadwal hanya tersedia di aplikasi Android. '
                      'Pengingat di atas tetap tampil di dalam aplikasi.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
