import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'data/database.dart';
import 'screens/home_shell.dart';
import 'screens/lock_screen.dart';
import 'screens/sambutan_screen.dart';
import 'services/drive_backup.dart';
import 'services/notification_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDatabase.open();
  final app = await AppState.open(db);
  runApp(PosPengepulApp(state: app));
  // Jadwalkan ulang notifikasi pengingat (Android) tanpa menahan tampilan.
  NotificationService.instance.apply(app).ignore();
  // Backup harian ke Google Drive bila diaktifkan dan sudah waktunya.
  DriveBackupService.instance.autoBackup(app).ignore();
}

class PosPengepulApp extends StatefulWidget {
  /// State yang sudah dimuat dari database. Null = data contoh di memori.
  final AppState? state;

  const PosPengepulApp({super.key, this.state});

  @override
  State<PosPengepulApp> createState() => _PosPengepulAppState();
}

class _PosPengepulAppState extends State<PosPengepulApp> {
  late final _state = widget.state ?? AppState();

  /// Kunci otomatis bila aplikasi ditinggal (di latar belakang) selama ini.
  static const autoLockAfter = Duration(minutes: 1);
  DateTime? _hiddenAt;
  late final _lifecycle = AppLifecycleListener(
    onHide: () => _hiddenAt = DateTime.now(),
    onShow: () {
      final since = _hiddenAt;
      _hiddenAt = null;
      if (since != null && DateTime.now().difference(since) >= autoLockAfter) {
        _state.lock();
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: Builder(
        builder: (context) => MaterialApp(
          title: AppScope.of(context).profile.name,
          debugShowCheckedModeBanner: false,
          // Bahasa Indonesia untuk kalender, tombol bawaan, dll.
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: AppScope.of(context).themeMode,
          home: AppScope.of(context).needsSetup
              ? const SambutanScreen()
              : const HomeShell(),
          // Layar kunci menutupi semua halaman tanpa membuang isian yang
          // sedang dikerjakan (mis. nota yang belum disimpan).
          builder: (context, child) => Stack(
            children: [
              ?child,
              if (AppScope.of(context).locked)
                const Positioned.fill(child: LockScreen()),
            ],
          ),
        ),
      ),
    );
  }
}
