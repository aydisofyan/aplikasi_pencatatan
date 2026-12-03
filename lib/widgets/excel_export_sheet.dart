import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/excel_export.dart';

/// Pilih periode, lalu bagikan laporan .xlsx (WA, Drive, email, dll).
Future<void> showExcelExport(BuildContext context) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final periods = <(String, DateTime?)>[
    ('Hari ini', today),
    ('7 hari terakhir', today.subtract(const Duration(days: 6))),
    ('Bulan ini', DateTime(now.year, now.month)),
    ('Semua data', null),
  ];
  final picked = await showModalBottomSheet<(String, DateTime?)>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Ekspor laporan Excel',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Berisi rekap harian & margin, nota setoran, rincian timbang, '
              'pengiriman, dan tabungan nelayan.',
            ),
          ),
          for (final p in periods)
            ListTile(
              leading: const Icon(Icons.date_range_rounded),
              title: Text(p.$1),
              onTap: () => Navigator.pop(context, p),
            ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  final app = AppScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = buildExcelReport(
      inbounds: app.inbounds,
      shipments: app.shipments,
      ledger: app.ledger,
      fishers: app.fishers,
      from: picked.$2,
    );
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    final name = 'Laporan_${app.profile.fileSlug}_$stamp.xlsx';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            name: name,
            mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          ),
        ],
        fileNameOverrides: [name],
        subject: 'Laporan ${app.profile.name} (${picked.$1})',
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Gagal membuat laporan Excel: $e')),
    );
  }
}
