import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format.dart';
import '../models.dart';
import '../theme.dart';
import 'common.dart';

enum NumpadMode { weight, money }

/// Logika isi angka numpad (dipakai di bottom sheet dan halaman timbang).
class NumpadBuffer {
  final NumpadMode mode;
  String text = '';

  NumpadBuffer(this.mode, [double? initial]) {
    if (initial != null && initial > 0) set(initial);
  }

  bool get isWeight => mode == NumpadMode.weight;
  bool get isEmpty => text.isEmpty;
  double get value => double.tryParse(text) ?? 0;

  /// Teks yang tampil di layar angka (tanpa satuan).
  String get display => isWeight
      ? (text.isEmpty ? '0' : text.replaceAll('.', ','))
      : formatRupiah(value).substring(3);

  void set(double v) {
    if (!isWeight) {
      text = v.round().toString();
    } else {
      text = v == v.roundToDouble()
          ? v.round().toString()
          : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
    }
  }

  void clear() => text = '';

  void press(String key) {
    switch (key) {
      case 'del':
        if (text.isNotEmpty) text = text.substring(0, text.length - 1);
      case '.':
        if (!isWeight || text.contains('.')) return;
        text = text.isEmpty ? '0.' : '$text.';
      case '000':
        if (text.isEmpty || text.length + 3 > 10) return;
        text += '000';
      default:
        if (text.contains('.')) {
          if (text.split('.')[1].length >= 2) return;
        } else if (text.length >= (isWeight ? 4 : 10)) {
          return;
        }
        text = text == '0' ? key : text + key;
    }
  }
}

/// Custom numpad besar untuk dipakai di pinggir pantai (tangan basah,
/// layar terkena matahari). Mengembalikan angka, atau null bila dibatalkan.
///
/// [check] dijalankan setiap tombol ditekan sehingga peringatan anomali
/// muncul langsung. Hasil kritis MENCEGAH penyimpanan sampai angka
/// diperbaiki; hasil peringatan (warning) tetap boleh disimpan.
Future<double?> showNumpadSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  NumpadMode mode = NumpadMode.weight,
  double? initial,
  AnomalyResult Function(double value)? check,
  String Function(double value)? preview,
  String confirmLabel = 'Simpan',
}) {
  return showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _NumpadSheet(
      title: title,
      subtitle: subtitle,
      mode: mode,
      initial: initial,
      check: check,
      preview: preview,
      confirmLabel: confirmLabel,
    ),
  );
}

class _NumpadSheet extends StatefulWidget {
  final String title;
  final String? subtitle;
  final NumpadMode mode;
  final double? initial;
  final AnomalyResult Function(double value)? check;
  final String Function(double value)? preview;
  final String confirmLabel;

  const _NumpadSheet({
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.initial,
    required this.check,
    required this.preview,
    required this.confirmLabel,
  });

  @override
  State<_NumpadSheet> createState() => _NumpadSheetState();
}

class _NumpadSheetState extends State<_NumpadSheet> {
  late final NumpadBuffer _buf = NumpadBuffer(widget.mode, widget.initial);

  AnomalyResult get _result => _buf.value > 0 && widget.check != null
      ? widget.check!(_buf.value)
      : const AnomalyResult.ok();

  void _confirm() {
    final v = _buf.value;
    if (v <= 0 || _result.level == AnomalyLevel.critical) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final result = _result;
    final blocked = result.level == AnomalyLevel.critical;

    // `reverse`: di layar pendek tombol angka tetap terlihat.
    return SingleChildScrollView(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (widget.subtitle != null)
            Text(
              widget.subtitle!,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          const SizedBox(height: 12),
          NumpadDisplay(
            buffer: _buf,
            caption: widget.preview != null && _buf.value > 0
                ? widget.preview!(_buf.value)
                : null,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            child: result.level == AnomalyLevel.ok
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: AnomalyBanner(
                      result: result,
                      mode: widget.mode,
                      onUseSuggestion: (v) => setState(() => _buf.set(v)),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          NumpadKeys(
            mode: widget.mode,
            onKey: (k) => setState(() => _buf.press(k)),
            onClear: () => setState(_buf.clear),
          ),
          const SizedBox(height: 4),
          if (blocked) const BlockedNotice(),
          FilledButton(
            onPressed: _buf.value > 0 && !blocked ? _confirm : null,
            child: Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

/// Layar angka besar berisi nilai numpad + satuan.
class NumpadDisplay extends StatelessWidget {
  final NumpadBuffer buffer;
  final String? caption;
  final String? label;
  final double fontSize;

  const NumpadDisplay({
    super.key,
    required this.buffer,
    this.caption,
    this.label,
    this.fontSize = 44,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final unitStyle = TextStyle(
      fontSize: fontSize / 2,
      color: cs.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );
    return Semantics(
      liveRegion: true,
      label: buffer.isWeight
          ? '${label ?? ''} ${buffer.display} kilogram'
          : 'Rupiah ${buffer.display}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            if (label != null)
              Text(
                label!,
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (!buffer.isWeight)
                            TextSpan(text: 'Rp ', style: unitStyle),
                          TextSpan(
                            text: buffer.display,
                            style: TextStyle(
                              fontSize: fontSize,
                              fontWeight: FontWeight.w800,
                              color: buffer.isEmpty
                                  ? cs.onSurfaceVariant
                                  : cs.onSurface,
                              fontFeatures: tabular,
                            ),
                          ),
                          if (buffer.isWeight)
                            TextSpan(text: ' kg', style: unitStyle),
                        ],
                      ),
                    ),
                  ),
                  if (caption != null)
                    Text(
                      caption!,
                      style: TextStyle(
                        color: cs.onSurfaceVariant,
                        fontFeatures: tabular,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grid tombol 0-9, koma/000, dan hapus.
class NumpadKeys extends StatelessWidget {
  final NumpadMode mode;
  final ValueChanged<String> onKey;
  final VoidCallback onClear;
  final double keyHeight;

  const NumpadKeys({
    super.key,
    required this.mode,
    required this.onKey,
    required this.onClear,
    this.keyHeight = 58,
  });

  @override
  Widget build(BuildContext context) {
    final isWeight = mode == NumpadMode.weight;
    return Column(
      children: [
        for (final row in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          [isWeight ? '.' : '000', '0', 'del'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final k in row) ...[
                  Expanded(
                    child: _Key(
                      label: k == '.' ? ',' : k,
                      icon: k == 'del' ? Icons.backspace_outlined : null,
                      height: keyHeight,
                      semantic: switch (k) {
                        'del' => 'Hapus satu angka. Tahan untuk hapus semua',
                        '.' => 'Koma desimal',
                        '000' => 'Tiga nol',
                        _ => k,
                      },
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onKey(k);
                      },
                      onLongPress: k == 'del'
                          ? () {
                              HapticFeedback.mediumImpact();
                              onClear();
                            }
                          : null,
                    ),
                  ),
                  if (k != row.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class BlockedNotice extends StatelessWidget {
  const BlockedNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        'Angka tidak wajar — perbaiki dulu untuk melanjutkan.',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: Theme.of(context).colorScheme.error,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AnomalyBanner extends StatelessWidget {
  final AnomalyResult result;
  final NumpadMode mode;
  final ValueChanged<double>? onUseSuggestion;

  const AnomalyBanner({
    super.key,
    required this.result,
    this.mode = NumpadMode.weight,
    this.onUseSuggestion,
  });

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    final critical = result.level == AnomalyLevel.critical;
    final bg = critical ? status.dangerContainer : status.warningContainer;
    final fg = critical ? status.onDangerContainer : status.onWarningContainer;
    final suggestion = result.suggestion;

    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              critical
                  ? Icons.error_outline_rounded
                  : Icons.warning_amber_rounded,
              color: fg,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    critical
                        ? 'Deteksi anomali: input dicegah'
                        : 'Deteksi anomali: perlu dicek',
                    style: TextStyle(color: fg, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(result.message ?? '', style: TextStyle(color: fg)),
                  if (suggestion != null && onUseSuggestion != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          foregroundColor: fg,
                          side: BorderSide(color: fg.withValues(alpha: 0.5)),
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => onUseSuggestion!(suggestion),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text(
                          'Maksudnya ${mode == NumpadMode.weight ? formatKg(suggestion) : formatRupiah(suggestion)}?',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final String label;
  final IconData? icon;
  final String semantic;
  final double height;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _Key({
    required this.label,
    required this.icon,
    required this.semantic,
    required this.height,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: semantic,
      excludeSemantics: true,
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          onLongPress: onLongPress,
          child: SizedBox(
            height: height,
            child: Center(
              child: icon != null
                  ? Icon(icon, color: cs.onSurface)
                  : Text(
                      label,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
