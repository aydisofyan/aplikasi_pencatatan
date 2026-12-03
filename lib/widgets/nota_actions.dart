import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../screens/keamanan_screen.dart';
import '../screens/timbang_screen.dart';
import '../theme.dart';

void _toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Bila kunci PIN aktif, batal/koreksi nota harus memasukkan PIN dulu
/// supaya nota tidak bisa diubah sembarang orang.
Future<bool> _authorize(BuildContext context, AppState app) async =>
    !app.hasPin || await showVerifyPin(context, app);

/// Tombol menu ⋮ berisi Koreksi dan Batalkan untuk satu nota.
class NotaMenuButton extends StatelessWidget {
  final InboundTx tx;
  final VoidCallback? onVoided;

  const NotaMenuButton({super.key, required this.tx, this.onVoided});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      tooltip: 'Koreksi atau batalkan nota',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: (v) async {
        if (v == 'edit') {
          await startCorrection(context, tx);
        } else if (await confirmVoidNota(context, tx)) {
          onVoided?.call();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'edit',
          child: ListTile(
            leading: Icon(Icons.edit_note_rounded),
            title: Text('Koreksi nota'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: 'void',
          child: ListTile(
            leading: Icon(Icons.cancel_outlined, color: cs.error),
            title: Text('Batalkan nota', style: TextStyle(color: cs.error)),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}

/// Buka layar Timbang berisi isi nota lama untuk diperbaiki.
Future<void> startCorrection(BuildContext context, InboundTx tx) async {
  final app = AppScope.read(context);
  if (!await _authorize(context, app) || !context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => TimbangScreen(editing: tx)));
}

/// Tanya alasan lalu batalkan nota. true bila nota benar-benar dibatalkan.
Future<bool> confirmVoidNota(BuildContext context, InboundTx tx) async {
  final app = AppScope.read(context);
  final blocker = app.changeBlocker(tx);
  if (blocker != null) {
    _toast(context, 'Nota tidak bisa dibatalkan. $blocker');
    return false;
  }
  if (!await _authorize(context, app) || !context.mounted) return false;
  final reason = await showDialog<String>(
    context: context,
    builder: (_) => _VoidDialog(tx: tx),
  );
  if (reason == null || !context.mounted) return false;
  app.voidInbound(tx, reason);
  _toast(context, 'Nota ${tx.id} dibatalkan.');
  return true;
}

class _VoidDialog extends StatefulWidget {
  final InboundTx tx;

  const _VoidDialog({required this.tx});

  @override
  State<_VoidDialog> createState() => _VoidDialogState();
}

class _VoidDialogState extends State<_VoidDialog> {
  String? _reason;
  final _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  String? get _final =>
      _reason == 'Lainnya' ? _other.text.trim().ifEmptyNull : _reason;

  @override
  Widget build(BuildContext context) {
    final tx = widget.tx;
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    return AlertDialog(
      icon: Icon(Icons.cancel_outlined, color: cs.error),
      title: Text('Batalkan nota ${tx.id}?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${tx.fisher.name} · ${formatDateTime(tx.date)}\n'
              '${formatKg(tx.totalKg)} · ${formatRupiah(tx.total)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: status.warningContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Stok gudang dikurangi ${formatKg(tx.totalKg)}'
                '${tx.savingsDeposit > 0 ? ' dan tabungan ${tx.fisher.name} '
                          'dikurangi ${formatRupiah(tx.savingsDeposit)}' : ''}. '
                'Nota tetap tampil di riwayat dengan tanda "Dibatalkan".',
                style: TextStyle(color: status.onWarningContainer),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Alasan pembatalan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in [...AppState.voidReasons, 'Lainnya'])
                  ChoiceChip(
                    label: Text(r),
                    selected: _reason == r,
                    onSelected: (_) => setState(() => _reason = r),
                  ),
              ],
            ),
            if (_reason == 'Lainnya') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _other,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Tulis alasannya'),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tidak jadi'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cs.error),
          onPressed: _final == null
              ? null
              : () => Navigator.pop(context, _final),
          child: const Text('Batalkan nota'),
        ),
      ],
    );
  }
}

extension on String {
  String? get ifEmptyNull => isEmpty ? null : this;
}
