import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../theme.dart';

/// Pratinjau pesan yang dikirim WA Gateway.
/// Saat ini simulasi — integrasi API gateway tinggal menggantikan bagian ini.
Future<void> showWhatsAppPreview(
  BuildContext context, {
  required String recipient,
  required String message,
  DateTime? sentAt,
  bool justSent = true,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _WhatsAppSheet(
      recipient: recipient,
      message: message,
      sentAt: sentAt ?? DateTime.now(),
      justSent: justSent,
    ),
  );
}

class _WhatsAppSheet extends StatefulWidget {
  final String recipient;
  final String message;
  final DateTime sentAt;
  final bool justSent;

  const _WhatsAppSheet({
    required this.recipient,
    required this.message,
    required this.sentAt,
    required this.justSent,
  });

  @override
  State<_WhatsAppSheet> createState() => _WhatsAppSheetState();
}

class _WhatsAppSheetState extends State<_WhatsAppSheet> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(
      ClipboardData(text: widget.message.replaceAll('*', '')),
    );
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: status.successContainer,
                child: Icon(
                  widget.justSent ? Icons.check_rounded : Icons.chat_rounded,
                  color: status.onSuccessContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.justSent
                          ? 'Tersimpan & terkirim'
                          : 'Pesan WhatsApp',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'Ke: ${widget.recipient}',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 340),
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    decoration: BoxDecoration(
                      color: status.waBubble,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(4),
                        bottomLeft: Radius.circular(14),
                        bottomRight: Radius.circular(14),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        SelectableText.rich(
                          _parseBold(widget.message, status.onWaBubble),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatTime(widget.sentAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: status.onWaBubble.withValues(alpha: 0.7),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.done_all_rounded,
                              size: 16,
                              color: const Color(0xFF34B7F1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Dikirim otomatis lewat WA Gateway (mode simulasi).',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _copy,
                  icon: Icon(
                    _copied ? Icons.check_rounded : Icons.copy_rounded,
                  ),
                  label: Text(_copied ? 'Tersalin' : 'Salin'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Selesai'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Mengubah *teks* gaya WhatsApp menjadi tebal.
  TextSpan _parseBold(String text, Color color) {
    final spans = <TextSpan>[];
    final parts = text.split('*');
    for (var i = 0; i < parts.length; i++) {
      spans.add(
        TextSpan(
          text: parts[i],
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null,
        ),
      );
    }
    return TextSpan(
      style: TextStyle(color: color, fontSize: 14.5, height: 1.4),
      children: spans,
    );
  }
}
