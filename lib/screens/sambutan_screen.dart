import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import 'backup_screen.dart';

/// Layar sambutan saat aplikasi pertama kali dibuka setelah di-install:
/// isi identitas usaha, lalu mulai dari awal, coba dengan data contoh,
/// atau pulihkan backup dari HP lama.
class SambutanScreen extends StatefulWidget {
  const SambutanScreen({super.key});

  @override
  State<SambutanScreen> createState() => _SambutanScreenState();
}

class _SambutanScreenState extends State<SambutanScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();

  @override
  void dispose() {
    for (final c in [_name, _owner, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  BusinessProfile get _profile => BusinessProfile(
    name: _name.text.trim(),
    owner: _owner.text.trim(),
    phone: _phone.text.trim(),
  );

  void _start({required bool demo}) {
    if (!_form.currentState!.validate()) return;
    AppScope.read(context).completeSetup(profile: _profile, demo: demo);
  }

  Future<void> _restore() async {
    final app = AppScope.read(context);
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const BackupScreen()));
    // Selesai bila pemulihan berhasil (data dari HP lama sudah masuk).
    if (app.fishers.isNotEmpty || app.inbounds.isNotEmpty) {
      app.markSetupDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final on = status.onHero;

    Widget feature(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: on),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: TextStyle(color: on, fontSize: 14)),
          ),
        ],
      ),
    );

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: status.heroGradient,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(32),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(Icons.sailing_rounded, color: on, size: 32),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Selamat datang',
                      style: TextStyle(
                        color: on,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Aplikasi pencatatan pengepul hasil laut',
                      style: TextStyle(color: on.withValues(alpha: 0.85)),
                    ),
                    const SizedBox(height: 18),
                    feature(
                      Icons.scale_rounded,
                      'Timbang setoran & nota WhatsApp',
                    ),
                    feature(Icons.savings_rounded, 'Tabungan nelayan'),
                    feature(
                      Icons.insights_rounded,
                      'Kirim ke pabrik, margin & laporan keuangan',
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Identitas usaha',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dipakai di judul nota WhatsApp. Bisa diubah nanti di '
                    'Profil.',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama usaha',
                      hintText: 'mis. Pengepul Kaduara Barat',
                      prefixIcon: Icon(Icons.storefront_rounded),
                    ),
                    validator: (v) => (v ?? '').trim().length < 3
                        ? 'Isi nama usaha (minimal 3 huruf)'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _owner,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama pemilik (boleh dikosongkan)',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'No. HP / WA (boleh dikosongkan)',
                      prefixIcon: Icon(Icons.phone_rounded),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => _start(demo: false),
                    icon: const Icon(Icons.rocket_launch_rounded),
                    label: const Text('Mulai dari awal'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _start(demo: true),
                    icon: const Icon(Icons.science_rounded),
                    label: const Text('Coba dengan data contoh'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Data contoh berisi nelayan dan transaksi rekaan untuk '
                    'mencoba fitur. Jangan dipakai untuk pencatatan sungguhan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: _restore,
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Pindah HP? Pulihkan dari backup'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
