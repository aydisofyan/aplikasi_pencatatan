import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../format.dart';
import '../services/drive_backup.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Backup dianggap perlu diulang setelah sekian hari.
const backupReminderAfter = Duration(days: 7);

bool backupOverdue(AppState app) =>
    app.lastBackupAt == null ||
    DateTime.now().difference(app.lastBackupAt!) > backupReminderAfter;

/// Backup seluruh data ke satu file (dikirim ke Google Drive, WhatsApp,
/// atau email lewat menu bagikan) dan pulihkan dari file tersebut.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _backup() async {
    final app = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final json = await app.createBackup();
      final now = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          'Backup_${app.profile.fileSlug}_${now.year}${two(now.month)}${two(now.day)}'
          '_${two(now.hour)}${two(now.minute)}.json';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              utf8.encode(json),
              name: name,
              mimeType: 'application/json',
            ),
          ],
          fileNameOverrides: [name],
          subject: 'Backup data ${app.profile.name} ${formatDate(now)}',
          text:
              'Backup data aplikasi pengepul. Simpan file ini, '
              'misalnya di Google Drive.',
        ),
      );
    } catch (e) {
      if (mounted) _toast('Gagal membuat backup: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Pilih file backup',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (file == null || !mounted) return;

    final BackupInfo info;
    try {
      info = AppState.readBackupInfo(await file.xFile.readAsString());
    } on FormatException catch (e) {
      _toast(e.message);
      return;
    } catch (e) {
      _toast('File tidak bisa dibuka: $e');
      return;
    }
    if (!mounted) return;
    await _confirmAndRestore(info);
  }

  /// Tampilkan ringkasan backup, lalu ganti data bila dikonfirmasi.
  Future<void> _confirmAndRestore(BackupInfo info) async {
    final app = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.restore_rounded),
        title: const Text('Pulihkan backup ini?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              info.createdAt == null
                  ? 'Waktu backup tidak diketahui.'
                  : 'Dibuat ${formatDateTime(info.createdAt!)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              '${info.fishers} nelayan · ${info.inbounds} nota setoran · '
              '${info.shipments} pengiriman',
            ),
            const SizedBox(height: 12),
            const Text(
              'Semua data di HP ini akan DIGANTI dengan isi backup. Catatan '
              'yang dibuat setelah backup ini akan hilang.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ganti dengan backup'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await app.restoreBackup(info);
      if (mounted) _toast('Data berhasil dipulihkan dari backup.');
    } on FormatException catch (e) {
      if (mounted) _toast(e.message);
    } catch (e) {
      if (mounted) _toast('Gagal memulihkan: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------- Google Drive
  Future<void> _driveAction(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on GoogleSignInException catch (e) {
      if (mounted) {
        _toast(
          e.code == GoogleSignInExceptionCode.canceled
              ? 'Login Google dibatalkan.'
              : 'Login Google gagal (${e.code.name}). Cek pengaturan '
                    'Client ID di Google Cloud.',
        );
      }
    } catch (e) {
      if (mounted) _toast('Google Drive: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _driveConnect() => _driveAction(() async {
    final app = AppScope.read(context);
    await DriveBackupService.instance.connect(app);
    app.setDriveAuto(true);
    await DriveBackupService.instance.backupNow(app);
    if (mounted) _toast('Terhubung. Backup pertama sudah tersimpan di Drive.');
  });

  Future<void> _driveBackupNow() => _driveAction(() async {
    await DriveBackupService.instance.backupNow(AppScope.read(context));
    if (mounted) _toast('Backup tersimpan di Google Drive.');
  });

  Future<void> _driveRestore() => _driveAction(() async {
    final files = await DriveBackupService.instance.listBackups();
    if (!mounted) return;
    if (files.isEmpty) {
      _toast('Belum ada backup di Google Drive akun ini.');
      return;
    }
    final picked = await showModalBottomSheet<DriveBackupFile>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Pilih backup di Google Drive',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            for (final (i, f) in files.indexed)
              ListTile(
                leading: const Icon(Icons.cloud_rounded),
                title: Text(formatDateTime(f.createdAt)),
                subtitle: Text(i == 0 ? 'Terbaru · ${f.name}' : f.name),
                onTap: () => Navigator.pop(context, f),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final info = await DriveBackupService.instance.fetch(picked);
    if (mounted) {
      setState(() => _busy = false);
      await _confirmAndRestore(info);
    }
  });

  Future<void> _driveDisconnect() => _driveAction(() async {
    await DriveBackupService.instance.disconnect(AppScope.read(context));
    if (mounted) _toast('Akun Google diputus. Backup lama tetap ada di Drive.');
  });

  Widget _driveCard(AppState app) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final service = DriveBackupService.instance;
    final note = TextStyle(color: cs.onSurfaceVariant, fontSize: 13);

    if (!DriveBackupService.supported) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_sync_rounded),
          title: const Text('Backup otomatis ke Google Drive'),
          subtitle: Text(
            kIsWeb || defaultTargetPlatform != TargetPlatform.android
                ? 'Hanya tersedia di aplikasi Android.'
                : 'Belum diaktifkan pengembang: Client ID Google belum diisi '
                      'di lib/config.dart.',
            style: note,
          ),
        ),
      );
    }

    final connected = service.connected && app.driveEmail != null;
    if (!connected) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.cloud_sync_rounded),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Backup otomatis ke Google Drive',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Login sekali dengan akun Google. Setelah itu data dibackup '
                'sendiri setiap selesai kirim ke pabrik dan setiap hari. Di HP '
                'baru cukup login akun yang sama lalu pulihkan.',
                style: note,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _driveConnect,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Hubungkan akun Google'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _driveAction(() async {
                        await service.connect(app);
                        if (mounted) setState(() {});
                        await _driveRestore();
                      }),
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Pulihkan dari Drive (HP baru)'),
              ),
            ],
          ),
        ),
      );
    }

    final last = app.lastDriveBackupAt;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.cloud_done_rounded, color: status.success),
            title: const Text('Google Drive terhubung'),
            subtitle: Text(app.driveEmail!),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.autorenew_rounded),
            title: const Text('Backup otomatis'),
            subtitle: Text(
              last == null
                  ? 'Setelah kirim ke pabrik & setiap hari'
                  : 'Terakhir ${formatDateTime(last)}',
            ),
            value: app.driveAuto,
            onChanged: app.setDriveAuto,
          ),
          const Divider(indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.cloud_upload_rounded),
            title: const Text('Backup ke Drive sekarang'),
            onTap: _busy ? null : _driveBackupNow,
          ),
          ListTile(
            leading: const Icon(Icons.restore_rounded),
            title: const Text('Pulihkan dari Drive'),
            subtitle: Text(
              'Menyimpan ${DriveBackupService.keep} backup terakhir',
              style: note,
            ),
            onTap: _busy ? null : _driveRestore,
          ),
          ListTile(
            leading: Icon(Icons.logout_rounded, color: cs.error),
            title: Text('Putuskan akun', style: TextStyle(color: cs.error)),
            onTap: _busy ? null : _driveDisconnect,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final overdue = backupOverdue(app);
    final last = app.lastBackupAt;

    return Scaffold(
      appBar: AppBar(title: const Text('Backup data')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: overdue
                  ? status.warningContainer
                  : status.successContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Icon(
                  overdue ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
                  size: 32,
                  color: overdue
                      ? status.onWarningContainer
                      : status.onSuccessContainer,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        last == null
                            ? 'Belum pernah backup'
                            : 'Backup terakhir ${relativeDay(last).toLowerCase()}, '
                                  '${formatTime(last)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: overdue
                              ? status.onWarningContainer
                              : status.onSuccessContainer,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        overdue
                            ? 'Kalau HP rusak atau hilang, catatan tabungan '
                                  'nelayan ikut hilang. Buat backup sekarang.'
                            : 'Data aman. Ulangi backup paling tidak '
                                  'seminggu sekali.',
                        style: TextStyle(
                          fontSize: 13,
                          color: overdue
                              ? status.onWarningContainer
                              : status.onSuccessContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _backup,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_rounded),
            label: const Text('Buat backup & simpan'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _restore,
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Pulihkan dari file backup'),
          ),

          const SectionHeader('Otomatis ke Google Drive'),
          _driveCard(app),

          const SectionHeader('Cara backup manual ke Google Drive'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  for (final (i, step) in const [
                    'Ketuk "Buat backup & simpan".',
                    'Di menu bagikan, pilih Drive (Google Drive).',
                    'Pilih folder, lalu ketuk Simpan. File bernama '
                        'Backup_namausaha_tanggal.json.',
                    'Untuk memulihkan di HP baru: unduh file itu dari Drive, '
                        'lalu ketuk "Pulihkan dari file backup".',
                  ].indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: cs.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: cs.onPrimaryContainer,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(step)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Isi backup: data nelayan, nota setoran, pengiriman, tabungan, '
            'dan pengaturan harga. PIN tidak ikut di-backup. Simpan file '
            'backup di tempat pribadi karena berisi data keuangan.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
