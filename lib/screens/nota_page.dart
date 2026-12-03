import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/nota_actions.dart';
import '../widgets/nota_image.dart';

/// Pratinjau nota (gambar sesuai template) + kirim sebagai gambar & chat.
class NotaPage extends StatefulWidget {
  final InboundTx tx;
  final bool justSaved;

  const NotaPage({super.key, required this.tx, this.justSaved = false});

  @override
  State<NotaPage> createState() => _NotaPageState();
}

class _NotaPageState extends State<NotaPage> {
  late final List<List<NotaRow>> _pages = paginateNota(
    buildNotaRows(widget.tx),
  );
  late final List<GlobalKey> _keys = [for (final _ in _pages) GlobalKey()];
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(notaTemplateAsset), context);
  }

  /// Nomor HP lokal (08xx) → format internasional untuk wa.me (628xx).
  String? get _waNumber {
    var digits = widget.tx.fisher.phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
    return digits;
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Kirim gambar nota + teks chat lewat menu bagikan (pilih WhatsApp).
  Future<void> _shareImage() async {
    final app = AppScope.read(context);
    setState(() => _busy = true);
    try {
      final files = <XFile>[];
      for (var i = 0; i < _keys.length; i++) {
        final bytes = await captureNota(_keys[i]);
        final suffix = _keys.length > 1 ? '_${i + 1}' : '';
        files.add(
          XFile.fromData(
            bytes,
            mimeType: 'image/png',
            name: 'Nota_${widget.tx.id}$suffix.png',
          ),
        );
      }
      await SharePlus.instance.share(
        ShareParams(
          files: files,
          fileNameOverrides: [for (final f in files) f.name],
          text: app.inboundMessage(widget.tx),
          subject: 'Nota ${widget.tx.id}',
        ),
      );
    } catch (e) {
      if (mounted) _toast('Gagal membagikan nota: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Buka chat WhatsApp nelayan dengan teks nota terisi.
  Future<void> _openChat() async {
    final app = AppScope.read(context);
    final text = Uri.encodeComponent(app.inboundMessage(widget.tx));
    final number = _waNumber;
    final uri = Uri.parse(
      number == null
          ? 'https://wa.me/?text=$text'
          : 'https://wa.me/$number?text=$text',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) _toast('WhatsApp tidak bisa dibuka di perangkat ini.');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final tx = widget.tx;

    return Scaffold(
      appBar: AppBar(
        title: Text('Nota ${tx.id}'),
        actions: [
          if (!tx.isVoided)
            NotaMenuButton(
              tx: tx,
              onVoided: () {
                if (mounted) setState(() {});
              },
            ),
          if (widget.justSaved)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Selesai'),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                if (tx.isVoided)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: status.dangerContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Nota ini DIBATALKAN (${tx.voidReason})'
                      '${tx.replacedBy == null ? '' : ', diganti nota ${tx.replacedBy}'}. '
                      'Jangan dikirim ke nelayan.',
                      style: TextStyle(
                        color: status.onDangerContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (widget.justSaved)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: status.successContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: status.onSuccessContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Nota tersimpan. Kirim ke ${tx.fisher.name} sebagai gambar atau chat.',
                            style: TextStyle(color: status.onSuccessContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (var i = 0; i < _pages.length; i++) ...[
                  if (_pages.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Lembar ${i + 1} dari ${_pages.length}',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  Semantics(
                    image: true,
                    label: 'Gambar nota ${tx.id} untuk ${tx.fisher.name}',
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 8),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: AspectRatio(
                        aspectRatio: notaWidth / notaHeight,
                        child: FittedBox(
                          child: RepaintBoundary(
                            key: _keys[i],
                            child: NotaSheet(
                              tx: tx,
                              rows: _pages[i],
                              page: i + 1,
                              pageCount: _pages.length,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Card(
                  child: ExpansionTile(
                    shape: const Border(),
                    leading: const Icon(Icons.chat_rounded),
                    title: const Text('Isi pesan chat'),
                    childrenPadding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      SelectableText(
                        app.inboundMessage(tx).replaceAll('*', ''),
                        style: const TextStyle(height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: cs.surface,
            elevation: 12,
            shadowColor: Colors.black38,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: tx.isVoided ? null : _openChat,
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('Chat WA'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        onPressed: _busy || tx.isVoided ? null : _shareImage,
                        icon: _busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.image_rounded),
                        label: const Text('Kirim gambar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
