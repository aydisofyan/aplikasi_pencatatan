import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../format.dart';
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
    final app = AppScope.read(context);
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

          const SectionHeader('Cara menyimpan ke Google Drive'),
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
