import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';

enum ReminderLevel { urgent, warning, info }

/// Ke mana pengguna diarahkan saat pengingat diketuk.
enum ReminderTarget { kirim, backup, pin, profil, riwayat, today }

/// Satu pengingat yang dihitung dari kondisi data saat ini.
/// [key] berubah bila kondisinya berubah, jadi pengingat yang sudah
/// ditutup akan muncul lagi kalau masalahnya terjadi lagi.
class Reminder {
  final String key;
  final ReminderLevel level;
  final IconData icon;
  final String title;
  final String message;
  final ReminderTarget target;
  final String action;

  const Reminder({
    required this.key,
    required this.level,
    required this.icon,
    required this.title,
    required this.message,
    required this.target,
    required this.action,
  });
}

/// Batas umur stok sebelum diingatkan untuk dikirim (ikan cepat turun mutu).
const stockAgeWarnDays = 1;
const stockAgeUrgentDays = 2;
const shipReminderHour = 15;

String _ymd(DateTime d) => '${d.year}${d.month}${d.day}';

/// Susun semua pengingat yang berlaku pada [now], paling penting di atas.
List<Reminder> buildReminders(AppState app, DateTime now) {
  final out = <Reminder>[];
  final today = dateOnly(now);

  // 1. Stok mengendap: hitung dari setoran tertua yang belum terkirim.
  if (app.totalStockKg > 0.001) {
    final lastShip = app.shipments.isEmpty ? null : app.shipments.first.date;
    final unsent = app.inbounds
        .where((t) => lastShip == null || t.date.isAfter(lastShip))
        .map((t) => t.date);
    final since = unsent.isEmpty
        ? lastShip
        : unsent.reduce((a, b) => a.isBefore(b) ? a : b);
    if (since != null) {
      final days = today.difference(dateOnly(since)).inDays;
      if (days >= stockAgeWarnDays) {
        out.add(
          Reminder(
            key: 'stock-${_ymd(since)}',
            level: days >= stockAgeUrgentDays
                ? ReminderLevel.urgent
                : ReminderLevel.warning,
            icon: Icons.inventory_2_rounded,
            title: 'Stok ${formatKg(app.totalStockKg)} belum dikirim',
            message:
                'Ada setoran sejak ${relativeDay(since).toLowerCase()} '
                '($days hari) yang belum dikirim ke pabrik. '
                'Mutu ikan bisa turun.',
            target: ReminderTarget.kirim,
            action: 'Kirim sekarang',
          ),
        );
      }
    }
  }

  // 2. Sore hari: sudah ada setoran hari ini tapi belum ada pengiriman.
  final todayIn = app.inbounds.where((t) => isSameDay(t.date, now));
  final todayShip = app.shipments.any((s) => isSameDay(s.date, now));
  if (now.hour >= shipReminderHour &&
      todayIn.isNotEmpty &&
      !todayShip &&
      app.totalStockKg > 0.001) {
    out.add(
      Reminder(
        key: 'ship-today-${_ymd(now)}',
        level: ReminderLevel.warning,
        icon: Icons.local_shipping_rounded,
        title: 'Belum kirim ke pabrik hari ini',
        message:
            '${todayIn.length} nota masuk hari ini. Margin hari ini baru '
            'terhitung setelah ada pengiriman.',
        target: ReminderTarget.kirim,
        action: 'Buat surat jalan',
      ),
    );
  }

  // 3. Backup lebih dari seminggu.
  final last = app.lastBackupAt;
  if (last == null || now.difference(last) > const Duration(days: 7)) {
    out.add(
      Reminder(
        key: 'backup-${last == null ? 'never' : _ymd(last)}',
        level: ReminderLevel.warning,
        icon: Icons.cloud_off_rounded,
        title: last == null
            ? 'Data belum pernah dibackup'
            : 'Backup terakhir ${now.difference(last).inDays} hari lalu',
        message:
            'Kalau HP rusak atau hilang, catatan tabungan nelayan ikut '
            'hilang. Simpan backup ke Google Drive.',
        target: ReminderTarget.backup,
        action: 'Backup sekarang',
      ),
    );
  }

  // 4. Hari pencatatan bukan hari ini.
  if (!isSameDay(app.workDay, now)) {
    out.add(
      Reminder(
        key: 'workday-${_ymd(app.workDay)}-${_ymd(now)}',
        level: ReminderLevel.warning,
        icon: Icons.calendar_month_rounded,
        title: 'Mencatat untuk ${formatDate(app.workDay)}',
        message:
            'Nota baru akan bertanggal ${formatDateLong(app.workDay)}, '
            'bukan hari ini.',
        target: ReminderTarget.today,
        action: 'Kembali ke hari ini',
      ),
    );
  }

  // 5. Nota hari ini yang lolos dengan peringatan anomali.
  final flagged = todayIn.where((t) => t.hasFlag).length;
  if (flagged > 0) {
    out.add(
      Reminder(
        key: 'flag-${_ymd(now)}-$flagged',
        level: ReminderLevel.info,
        icon: Icons.warning_amber_rounded,
        title: '$flagged nota hari ini perlu dicek',
        message:
            'Ada berat atau harga yang tidak biasa tapi tetap disimpan. '
            'Pastikan tidak salah ketik.',
        target: ReminderTarget.riwayat,
        action: 'Lihat riwayat',
      ),
    );
  }

  // 6. Keamanan dan kelengkapan profil.
  if (!app.hasPin) {
    out.add(
      const Reminder(
        key: 'pin',
        level: ReminderLevel.info,
        icon: Icons.lock_open_rounded,
        title: 'Kunci PIN belum aktif',
        message: 'Lindungi data transaksi dan tabungan nelayan dengan PIN.',
        target: ReminderTarget.pin,
        action: 'Aktifkan PIN',
      ),
    );
  }
  if (app.profile.owner.isEmpty || app.profile.phone.isEmpty) {
    out.add(
      const Reminder(
        key: 'profile',
        level: ReminderLevel.info,
        icon: Icons.storefront_rounded,
        title: 'Lengkapi profil usaha',
        message: 'Nama pemilik dan nomor HP belum diisi.',
        target: ReminderTarget.profil,
        action: 'Lengkapi',
      ),
    );
  }

  out.sort((a, b) => a.level.index.compareTo(b.level.index));
  return out;
}
