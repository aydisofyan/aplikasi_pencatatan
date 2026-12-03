import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pos_pengepul/app_state.dart';
import 'package:pos_pengepul/data/database.dart';
import 'package:pos_pengepul/services/drive_backup.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Google Drive tiruan di memori.
class FakeStore implements BackupStore {
  final files = <String, (DriveBackupFile, String)>{};
  var _n = 0;
  var _clock = DateTime(2026, 1, 1);

  @override
  Future<void> upload(String name, String content) async {
    _clock = _clock.add(const Duration(minutes: 1));
    final id = 'f${_n++}';
    files[id] = (
      DriveBackupFile(id: id, name: name, createdAt: _clock),
      content,
    );
  }

  @override
  Future<List<DriveBackupFile>> list() async =>
      [for (final f in files.values) f.$1]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<String> download(String id) async => files[id]!.$2;

  @override
  Future<void> delete(String id) async => files.remove(id);
}

void main() {
  sqfliteFfiInit();

  late Directory dir;
  late FakeStore store;
  final service = DriveBackupService.instance;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('drive_test');
    store = FakeStore();
    service.storeOverride = store;
  });
  tearDown(() {
    service.storeOverride = null;
    dir.deleteSync(recursive: true);
  });

  Future<AppDatabase> openDb(String name) =>
      AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/$name');

  test('backup ke Drive lalu pulihkan di HP baru', () async {
    final oldDb = await openDb('lama.db');
    final oldApp = await AppState.open(oldDb, demo: true);
    oldApp
      ..setDriveAccount('pengepul@gmail.com')
      ..addFisher(name: 'Pak Baru', boat: 'KM Baru', phone: '0812');
    await service.backupNow(oldApp);
    expect(store.files, hasLength(1));
    expect(oldApp.lastDriveBackupAt, isNotNull);
    expect(oldApp.lastBackupAt, isNotNull); // dihitung sebagai backup juga
    // Pengaturan akun Drive milik HP ini tidak ikut ke file backup.
    expect(store.files.values.first.$2, isNot(contains('pengepul@gmail.com')));

    final newDb = await openDb('baru.db');
    final newApp = await AppState.open(newDb, demo: true);
    final files = await service.listBackups();
    await newApp.restoreBackup(await service.fetch(files.first));
    expect(newApp.fishers.map((f) => f.name), contains('Pak Baru'));
    await oldDb.close();
    await newDb.close();
  });

  test('hanya 10 backup terbaru yang disimpan', () async {
    final db = await openDb('prune.db');
    addTearDown(db.close);
    final app = await AppState.open(db, demo: true);
    for (var i = 0; i < 13; i++) {
      await service.backupNow(app);
    }
    final files = await store.list();
    expect(files, hasLength(DriveBackupService.keep));
    // Yang terhapus adalah 3 backup paling lama.
    expect(files.last.id, 'f3');
  });

  test('backup otomatis hanya jalan bila aktif dan sudah waktunya', () async {
    final db = await openDb('auto.db');
    addTearDown(db.close);
    final app = await AppState.open(db, demo: true);
    final now = DateTime.now();
    expect(DriveBackupService.isDue(app, now), isFalse); // belum diaktifkan

    app.setDriveAuto(true);
    expect(DriveBackupService.isDue(app, now), isTrue); // belum pernah
    expect(await service.autoBackup(app), isTrue);
    expect(store.files, hasLength(1));

    // Baru saja backup: harian tidak jalan, tapi setelah kirim (force) jalan.
    expect(await service.autoBackup(app), isFalse);
    expect(await service.autoBackup(app, force: true), isTrue);
    expect(store.files, hasLength(2));

    app.recordDriveBackup(now.subtract(const Duration(hours: 21)));
    expect(DriveBackupService.isDue(app, now), isTrue);

    app.setDriveAuto(false);
    expect(await service.autoBackup(app, force: true), isFalse);
  });

  test('pengaturan Drive tersimpan setelah aplikasi dibuka ulang', () async {
    final db = await openDb('a.db');
    final app = await AppState.open(db, demo: true);
    final at = DateTime(2026, 12, 3, 17, 5);
    app
      ..setDriveAccount('pengepul@gmail.com')
      ..setDriveAuto(true)
      ..recordDriveBackup(at);
    await app.flush();
    final reopened = await AppState.open(db, demo: true);
    expect(reopened.driveEmail, 'pengepul@gmail.com');
    expect(reopened.driveAuto, isTrue);
    expect(reopened.lastDriveBackupAt, at);
    await db.close();
  });
}
