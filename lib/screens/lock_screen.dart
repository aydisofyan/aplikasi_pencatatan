import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/pin_pad.dart';

/// Layar kunci yang menutupi seluruh aplikasi sampai PIN benar.
/// Setelah 5 kali salah, isian dikunci 30 detik.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  static const maxAttempts = 5;
  static const cooldown = Duration(seconds: 30);

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  int _failed = 0;
  DateTime? _blockedUntil;
  Timer? _timer;
  String? _error;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool get _blocked =>
      _blockedUntil != null && DateTime.now().isBefore(_blockedUntil!);

  void _startCooldown() {
    _blockedUntil = DateTime.now().add(LockScreen.cooldown);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (!_blocked) {
        t.cancel();
        setState(() {
          _failed = 0;
          _blockedUntil = null;
          _error = null;
        });
      } else {
        setState(() => _error = _cooldownText);
      }
    });
  }

  String get _cooldownText {
    final s = _blockedUntil!.difference(DateTime.now()).inSeconds + 1;
    return 'Terlalu banyak salah. Coba lagi dalam $s detik.';
  }

  Future<bool> _submit(String pin) async {
    final app = AppScope.read(context);
    if (app.unlock(pin)) return true;
    setState(() {
      _failed++;
      final left = LockScreen.maxAttempts - _failed;
      if (left <= 0) {
        _startCooldown();
        _error = _cooldownText;
      } else {
        _error = 'PIN salah. Sisa $left percobaan.';
      }
    });
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final status = context.status;
    return Material(
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: status.heroGradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    AppScope.of(context).profile.name,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 22),
                  PinPad(
                    title: 'Masukkan PIN',
                    subtitle:
                        'Aplikasi dikunci untuk melindungi data '
                        'transaksi dan tabungan nelayan.',
                    error: _error,
                    enabled: !_blocked,
                    foreground: Colors.white,
                    onCompleted: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
