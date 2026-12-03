import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const pinLength = 6;

/// Isian PIN 6 angka: titik-titik penanda + tombol angka besar.
/// [onCompleted] dipanggil saat 6 angka terisi; kembalikan `false` untuk
/// menandai PIN salah (titik bergetar lalu dikosongkan).
class PinPad extends StatefulWidget {
  final String title;
  final String? subtitle;
  final String? error;
  final bool enabled;
  final Color? foreground;
  final Future<bool> Function(String pin) onCompleted;

  const PinPad({
    super.key,
    required this.title,
    required this.onCompleted,
    this.subtitle,
    this.error,
    this.enabled = true,
    this.foreground,
  });

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> with SingleTickerProviderStateMixin {
  String _pin = '';
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  Future<void> _press(String digit) async {
    if (!widget.enabled || _pin.length >= pinLength) return;
    HapticFeedback.selectionClick();
    setState(() => _pin += digit);
    if (_pin.length < pinLength) return;
    final ok = await widget.onCompleted(_pin);
    if (!mounted) return;
    if (!ok) {
      HapticFeedback.heavyImpact();
      await _shake.forward(from: 0);
    }
    if (mounted) setState(() => _pin = '');
  }

  void _delete() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = widget.foreground ?? cs.onSurface;

    Widget key(Widget child, VoidCallback? onTap, {String? label}) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: fg.withValues(alpha: 0.08),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: widget.enabled ? onTap : null,
              child: SizedBox(height: 62, child: Center(child: child)),
            ),
          ),
        ),
      ),
    );

    Widget digit(String d) => key(
      ExcludeSemantics(
        child: Text(
          d,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
      () => _press(d),
      label: d,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.subtitle!,
            textAlign: TextAlign.center,
            style: TextStyle(color: fg.withValues(alpha: 0.75)),
          ),
        ],
        const SizedBox(height: 22),
        // Titik penanda jumlah angka yang sudah diketik
        AnimatedBuilder(
          animation: _shake,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              math.sin(_shake.value * math.pi * 6) * 12 * (1 - _shake.value),
              0,
            ),
            child: child,
          ),
          child: Semantics(
            label: '${_pin.length} dari $pinLength angka PIN terisi',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < pinLength; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? fg : Colors.transparent,
                      border: Border.all(color: fg, width: 2),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: Center(
            child: widget.error == null
                ? null
                : Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: widget.foreground == null
                            ? cs.error
                            : const Color(0xFFFECACA),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            children: [
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Row(children: [for (final d in row) digit(d)]),
              Row(
                children: [
                  const Expanded(child: SizedBox()),
                  digit('0'),
                  key(
                    Icon(Icons.backspace_outlined, color: fg),
                    _delete,
                    label: 'Hapus',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
