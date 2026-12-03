import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';
import 'backup_screen.dart';

/// Pengaturan keamanan: aktifkan, ubah, atau matikan kunci PIN.
class KeamananScreen extends StatelessWidget {
  const KeamananScreen({super.key});

  Future<void> _enable(BuildContext context, AppState app) async {
    final pin = await showCreatePin(context);
    if (pin == null || !context.mounted) return;
    app.setPin(pin);
    _toast(context, 'Kunci PIN aktif.');
  }

  Future<void> _disable(BuildContext context, AppState app) async {
    if (!await showVerifyPin(context, app) || !context.mounted) return;
    app.clearPin();
    _toast(context, 'Kunci PIN dimatikan.');
  }

  Future<void> _change(BuildContext context, AppState app) async {
    if (!await showVerifyPin(context, app) || !context.mounted) return;
    final pin = await showCreatePin(context, title: 'Buat PIN baru');
    if (pin == null || !context.mounted) return;
    app.setPin(pin);
    _toast(context, 'PIN berhasil diganti.');
  }

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;

    return Scaffold(
      appBar: AppBar(title: const Text('Keamanan & backup')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: app.hasPin
                  ? status.successContainer
                  : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Icon(
                  app.hasPin ? Icons.verified_user_rounded : Icons.lock_open,
                  size: 32,
                  color: app.hasPin
                      ? status.onSuccessContainer
                      : cs.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    app.hasPin
                        ? 'Aplikasi terlindungi PIN. PIN diminta setiap '
                              'aplikasi dibuka atau ditinggal lebih dari 1 menit.'
                        : 'Siapa pun yang memegang HP ini bisa membuka data '
                              'transaksi dan tabungan nelayan.',
                    style: TextStyle(
                      color: app.hasPin
                          ? status.onSuccessContainer
                          : cs.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Kunci PIN'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.pin_rounded),
                  title: const Text('Kunci aplikasi dengan PIN'),
                  subtitle: const Text('PIN 6 angka'),
                  value: app.hasPin,
                  onChanged: (v) =>
                      v ? _enable(context, app) : _disable(context, app),
                ),
                if (app.hasPin) ...[
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.password_rounded),
                    title: const Text('Ubah PIN'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _change(context, app),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: const Icon(Icons.lock_rounded),
                    title: const Text('Kunci sekarang'),
                    subtitle: const Text('Misalnya sebelum HP dipinjamkan'),
                    onTap: app.lock,
                  ),
                ],
              ],
            ),
          ),
          const SectionHeader('Backup data'),
          Card(
            child: ListTile(
              leading: Icon(
                backupOverdue(app)
                    ? Icons.cloud_off_rounded
                    : Icons.cloud_done_rounded,
                color: backupOverdue(app) ? status.warning : status.success,
              ),
              title: const Text('Backup & pulihkan'),
              subtitle: Text(
                app.lastBackupAt == null
                    ? 'Belum pernah backup'
                    : 'Terakhir ${formatDateTime(app.lastBackupAt!)}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const BackupScreen())),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Lupa PIN? PIN tidak bisa dipulihkan karena hanya disimpan dalam '
            'bentuk acak (hash). Satu-satunya cara adalah menghapus data '
            'aplikasi lewat Pengaturan HP, dan semua catatan ikut terhapus. '
            'Simpan PIN di tempat yang aman.',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Minta PIN baru dua kali (buat + ulangi). Null bila dibatalkan.
Future<String?> showCreatePin(BuildContext context, {String? title}) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => _CreatePinPage(title: title)),
    );

/// Minta PIN saat ini. true bila benar.
Future<bool> showVerifyPin(BuildContext context, AppState app) async =>
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => _VerifyPinPage(app: app))) ??
    false;

class _CreatePinPage extends StatefulWidget {
  final String? title;

  const _CreatePinPage({this.title});

  @override
  State<_CreatePinPage> createState() => _CreatePinPageState();
}

class _CreatePinPageState extends State<_CreatePinPage> {
  String? _first;
  String? _error;

  Future<bool> _submit(String pin) async {
    if (_first == null) {
      if (RegExp(r'^(\d)\1+$').hasMatch(pin) ||
          '0123456789'.contains(pin) ||
          '9876543210'.contains(pin)) {
        setState(() => _error = 'PIN terlalu mudah ditebak. Pilih yang lain.');
        return false;
      }
      setState(() {
        _first = pin;
        _error = null;
      });
      return true;
    }
    if (pin != _first) {
      setState(() {
        _first = null;
        _error = 'PIN tidak sama. Ulangi dari awal.';
      });
      return false;
    }
    Navigator.of(context).pop(pin);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: PinPad(
              key: ValueKey(_first == null),
              title: _first == null
                  ? (widget.title ?? 'Buat PIN')
                  : 'Ulangi PIN',
              subtitle: _first == null
                  ? 'Ketik 6 angka yang mudah kamu ingat.'
                  : 'Ketik sekali lagi untuk memastikan.',
              error: _error,
              onCompleted: _submit,
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifyPinPage extends StatefulWidget {
  final AppState app;

  const _VerifyPinPage({required this.app});

  @override
  State<_VerifyPinPage> createState() => _VerifyPinPageState();
}

class _VerifyPinPageState extends State<_VerifyPinPage> {
  String? _error;

  Future<bool> _submit(String pin) async {
    if (widget.app.verifyPin(pin)) {
      Navigator.of(context).pop(true);
      return true;
    }
    setState(() => _error = 'PIN salah.');
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: PinPad(
              title: 'Masukkan PIN saat ini',
              error: _error,
              onCompleted: _submit,
            ),
          ),
        ),
      ),
    );
  }
}
