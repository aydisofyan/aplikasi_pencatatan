import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../app_state.dart';

/// Notifikasi terjadwal di HP Android: tetap muncul walau aplikasi ditutup.
/// Di web dan saat test, semua fungsi di sini tidak melakukan apa-apa.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  static const _shipId = 1;
  static const _backupId = 2;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Hanya Android yang didukung (aplikasi ini ditujukan untuk HP Android).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'pengingat',
      'Pengingat',
      channelDescription: 'Pengingat kirim ke pabrik dan backup data',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    if (!supported || _ready) return;
    tzdata.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  /// Minta izin notifikasi (Android 13+). true bila diizinkan.
  Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  /// Samakan jadwal notifikasi dengan pengaturan di [app].
  Future<void> apply(AppState app) async {
    if (!supported) return;
    await init();
    await _plugin.cancel(id: _shipId);
    await _plugin.cancel(id: _backupId);

    final ship = app.shipNotifyAt;
    if (ship != null) {
      await _plugin.zonedSchedule(
        id: _shipId,
        title: 'Waktunya kirim ke pabrik',
        body: 'Cek stok gudang dan buat surat jalan supaya mutu ikan terjaga.',
        scheduledDate: _next(ship),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
    if (app.backupNotify) {
      await _plugin.zonedSchedule(
        id: _backupId,
        title: 'Backup data mingguan',
        body: 'Simpan backup ke Google Drive agar tabungan nelayan aman.',
        scheduledDate: _next(
          const TimeOfDay(hour: 19, minute: 0),
          weekday: DateTime.sunday,
        ),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  /// Waktu terdekat berikutnya untuk jam [t] (dan hari [weekday] bila ada).
  static tz.TZDateTime _next(TimeOfDay t, {int? weekday}) {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      t.hour,
      t.minute,
    );
    while (!at.isAfter(now) || (weekday != null && at.weekday != weekday)) {
      at = at.add(const Duration(days: 1));
    }
    return at;
  }
}
