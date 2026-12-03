import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../app_state.dart';
import '../config.dart';

/// Satu file backup di Google Drive.
class DriveBackupFile {
  final String id;
  final String name;
  final DateTime createdAt;

  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.createdAt,
  });
}

/// Tempat menyimpan file backup. Di aplikasi memakai Google Drive; di test
/// diganti tiruan supaya logikanya bisa diuji tanpa internet.
abstract class BackupStore {
  Future<void> upload(String name, String content);
  Future<List<DriveBackupFile>> list(); // terbaru dulu
  Future<String> download(String id);
  Future<void> delete(String id);
}

/// Backup ke folder data aplikasi di Google Drive (appDataFolder): tersembunyi
/// dari tampilan Drive biasa, hanya bisa dibaca aplikasi ini dengan akun
/// Google yang sama, termasuk di HP baru.
class GoogleDriveStore implements BackupStore {
  final drive.DriveApi _api;

  GoogleDriveStore(http.Client client) : _api = drive.DriveApi(client);

  @override
  Future<void> upload(String name, String content) async {
    final bytes = utf8.encode(content);
    await _api.files.create(
      drive.File(name: name, parents: ['appDataFolder']),
      uploadMedia: drive.Media(Stream.value(bytes), bytes.length),
    );
  }

  @override
  Future<List<DriveBackupFile>> list() async {
    final res = await _api.files.list(
      spaces: 'appDataFolder',
      orderBy: 'createdTime desc',
      pageSize: 100,
      $fields: 'files(id,name,createdTime)',
    );
    return [
      for (final f in res.files ?? const <drive.File>[])
        DriveBackupFile(
          id: f.id!,
          name: f.name ?? '',
          createdAt: f.createdTime?.toLocal() ?? DateTime(2000),
        ),
    ];
  }

  @override
  Future<String> download(String id) async {
    final media = await _api.files.get(
      id,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    return utf8.decodeStream(media.stream);
  }

  @override
  Future<void> delete(String id) => _api.files.delete(id);
}

/// Klien HTTP yang menempelkan token akses Google ke setiap permintaan.
class _AuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final _inner = http.Client();

  _AuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }
}

/// Login Google + backup otomatis ke Google Drive.
class DriveBackupService {
  DriveBackupService._();
  static final instance = DriveBackupService._();

  static const _scopes = ['https://www.googleapis.com/auth/drive.appdata'];

  /// Jumlah backup yang disimpan di Drive; yang lebih lama dihapus.
  static const keep = 10;

  /// Backup otomatis harian diulang bila backup Drive terakhir lebih lama
  /// dari ini.
  static const autoInterval = Duration(hours: 20);

  /// Diisi di test untuk mengganti Google Drive dengan tiruan.
  @visibleForTesting
  BackupStore? storeOverride;

  GoogleSignInAccount? _account;
  bool _initialized = false;

  /// Fitur hanya aktif di Android dan bila Client ID sudah diisi.
  static bool get supported =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      googleServerClientId.isNotEmpty;

  bool get connected => storeOverride != null || _account != null;
  String? get email => _account?.email;

  /// Siapkan login dan pulihkan sesi sebelumnya tanpa menampilkan apa pun.
  Future<void> init() async {
    if (!supported || _initialized) return;
    _initialized = true;
    final g = GoogleSignIn.instance;
    await g.initialize(serverClientId: googleServerClientId);
    try {
      _account = await g.attemptLightweightAuthentication();
    } catch (_) {
      _account = null;
    }
  }

  /// Login Google dan izinkan akses ke folder data aplikasi di Drive.
  Future<void> connect(AppState app) async {
    await init();
    final g = GoogleSignIn.instance;
    final account = await g.authenticate(scopeHint: _scopes);
    await account.authorizationClient.authorizeScopes(_scopes);
    _account = account;
    app.setDriveAccount(account.email);
  }

  Future<void> disconnect(AppState app) async {
    if (supported) await GoogleSignIn.instance.disconnect();
    _account = null;
    app
      ..setDriveAccount(null)
      ..setDriveAuto(false);
  }

  /// [interactive] = boleh menampilkan layar izin Google bila token habis.
  Future<BackupStore?> _store({required bool interactive}) async {
    final override = storeOverride;
    if (override != null) return override;
    final account = _account;
    if (account == null) return null;
    final headers = await account.authorizationClient.authorizationHeaders(
      _scopes,
      promptIfNecessary: interactive,
    );
    return headers == null ? null : GoogleDriveStore(_AuthClient(headers));
  }

  /// Unggah backup baru, lalu hapus yang lebih lama dari [keep] terbaru.
  Future<void> backupNow(AppState app, {bool interactive = true}) async {
    final store = await _store(interactive: interactive);
    if (store == null) throw StateError('Akun Google belum terhubung.');
    final json = await app.createBackup();
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    await store.upload(
      'Backup_${app.profile.fileSlug}_${now.year}${two(now.month)}'
      '${two(now.day)}_${two(now.hour)}${two(now.minute)}.json',
      json,
    );
    for (final old in pruneList(await store.list())) {
      await store.delete(old.id);
    }
    app.recordDriveBackup(now);
  }

  /// File yang perlu dihapus agar tersisa [keep] backup terbaru.
  static List<DriveBackupFile> pruneList(List<DriveBackupFile> files) {
    final sorted = [...files]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.length <= keep ? const [] : sorted.sublist(keep);
  }

  /// Apakah backup otomatis perlu dijalankan sekarang.
  static bool isDue(AppState app, DateTime now, {bool force = false}) {
    if (!app.driveAuto) return false;
    if (force) return true;
    final last = app.lastDriveBackupAt;
    return last == null || now.difference(last) >= autoInterval;
  }

  /// Backup diam-diam bila waktunya (saat aplikasi dibuka, atau [force]
  /// setelah pengiriman ke pabrik). Gagal = dicoba lagi lain kali.
  Future<bool> autoBackup(AppState app, {bool force = false}) async {
    if (!isDue(app, DateTime.now(), force: force)) return false;
    try {
      await init();
      if (!connected) return false;
      await backupNow(app, interactive: false);
      return true;
    } catch (e) {
      debugPrint('Backup otomatis ke Drive gagal: $e');
      return false;
    }
  }

  Future<List<DriveBackupFile>> listBackups() async {
    final store = await _store(interactive: true);
    if (store == null) throw StateError('Akun Google belum terhubung.');
    return store.list();
  }

  Future<BackupInfo> fetch(DriveBackupFile file) async {
    final store = await _store(interactive: true);
    if (store == null) throw StateError('Akun Google belum terhubung.');
    return AppState.readBackupInfo(await store.download(file.id));
  }
}
