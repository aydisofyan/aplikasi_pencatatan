import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/excel_export_sheet.dart';
import 'backup_screen.dart';
import 'data_master_screen.dart';
import 'keamanan_screen.dart';
import 'keuangan_screen.dart';
import 'pengingat_screen.dart';

const appVersion = '1.0.0';

/// Avatar bulat berisi inisial usaha.
class ProfileAvatar extends StatelessWidget {
  final double size;
  final bool onHero;

  const ProfileAvatar({super.key, this.size = 44, this.onHero = false});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final status = context.status;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: onHero ? null : status.heroGradient,
          color: onHero ? Colors.white.withValues(alpha: 0.18) : null,
          border: onHero
              ? Border.all(color: Colors.white.withValues(alpha: 0.4), width: 2)
              : null,
        ),
        child: Text(
          app.profile.initials,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }
}

/// Halaman Profil: identitas usaha dan semua pengaturan aplikasi.
class ProfilScreen extends StatelessWidget {
  const ProfilScreen({super.key});

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final p = app.profile;
    final overdue = backupOverdue(app);

    Widget group(String title, List<Widget> tiles) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title),
        Card(
          child: Column(
            children: [
              for (final (i, t) in tiles.indexed) ...[
                if (i > 0) const Divider(indent: 64, endIndent: 16),
                t,
              ],
            ],
          ),
        ),
      ],
    );

    Widget tile({
      required IconData icon,
      required Color color,
      required String title,
      String? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
    }) => ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark
                ? 0.22
                : 0.12,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: color),
      ),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing:
          trailing ??
          (onTap == null ? null : const Icon(Icons.chevron_right_rounded)),
      onTap: onTap,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          GradientCard(
            child: Row(
              children: [
                const ProfileAvatar(size: 62, onHero: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        style: TextStyle(
                          color: status.onHero,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (p.owner.isNotEmpty || p.phone.isNotEmpty)
                        Text(
                          [
                            p.owner,
                            p.phone,
                          ].where((e) => e.isNotEmpty).join(' · '),
                          style: TextStyle(
                            color: status.onHero.withValues(alpha: 0.85),
                          ),
                        ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${app.fishers.length} nelayan · tabungan '
                          '${formatRupiahShort(app.totalSavings)}',
                          style: TextStyle(
                            color: status.onHero,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          group('Usaha', [
            tile(
              icon: Icons.storefront_rounded,
              color: AppColors.ocean,
              title: 'Profil usaha',
              subtitle: p.owner.isEmpty && p.address.isEmpty
                  ? 'Lengkapi nama pemilik, alamat, dan no. HP'
                  : 'Nama, pemilik, alamat, no. HP',
              onTap: () => _open(context, const ProfilUsahaPage()),
            ),
            tile(
              icon: Icons.category_rounded,
              color: const Color(0xFF0891B2),
              title: 'Data master',
              subtitle:
                  '${app.activeCommodities.length} komoditas · '
                  '${app.drivers.length} sopir · ${app.factories.length} pabrik',
              onTap: () => _open(context, const DataMasterScreen()),
            ),
          ]),

          group('Laporan', [
            tile(
              icon: Icons.insights_rounded,
              color: const Color(0xFF7C3AED),
              title: 'Keuangan',
              subtitle: 'Harian, bulanan, dan tahunan',
              onTap: () => _open(context, const KeuanganScreen()),
            ),
            tile(
              icon: Icons.table_view_rounded,
              color: const Color(0xFF16A34A),
              title: 'Ekspor laporan Excel',
              subtitle: 'Bagikan ke WA, Drive, atau email',
              onTap: () => showExcelExport(context),
            ),
          ]),

          group('Keamanan & data', [
            tile(
              icon: app.hasPin ? Icons.lock_rounded : Icons.lock_open_rounded,
              color: app.hasPin ? status.success : status.warning,
              title: 'Kunci PIN',
              subtitle: app.hasPin ? 'Aktif' : 'Belum aktif',
              onTap: () => _open(context, const KeamananScreen()),
            ),
            tile(
              icon: overdue
                  ? Icons.cloud_off_rounded
                  : Icons.cloud_done_rounded,
              color: overdue ? status.warning : status.success,
              title: 'Backup & pulihkan',
              subtitle: app.lastBackupAt == null
                  ? 'Belum pernah backup'
                  : 'Terakhir ${formatDateTime(app.lastBackupAt!)}',
              onTap: () => _open(context, const BackupScreen()),
            ),
          ]),

          const SectionHeader('Tampilan'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tema aplikasi',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_rounded),
                          label: Text('Terang'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_rounded),
                          label: Text('Gelap'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded),
                          label: Text('Sistem'),
                        ),
                      ],
                      selected: {app.themeMode},
                      onSelectionChanged: (s) => app.setThemeMode(s.first),
                    ),
                  ),
                ],
              ),
            ),
          ),

          group('Lainnya', [
            tile(
              icon: Icons.notifications_active_rounded,
              color: cs.error,
              title: 'Pengingat & notifikasi',
              subtitle:
                  '${app.remindersAt(DateTime.now()).length} pengingat aktif',
              onTap: () => _open(context, const PengingatScreen()),
            ),
            tile(
              icon: Icons.menu_book_rounded,
              color: const Color(0xFFD97706),
              title: 'Panduan singkat',
              subtitle: 'Cara timbang, kirim, backup',
              onTap: () => _open(context, const PanduanPage()),
            ),
            tile(
              icon: Icons.info_rounded,
              color: cs.onSurfaceVariant,
              title: 'Tentang aplikasi',
              subtitle: 'Versi $appVersion',
              onTap: () => _open(context, const TentangPage()),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Form identitas usaha.
class ProfilUsahaPage extends StatefulWidget {
  const ProfilUsahaPage({super.key});

  @override
  State<ProfilUsahaPage> createState() => _ProfilUsahaPageState();
}

class _ProfilUsahaPageState extends State<ProfilUsahaPage> {
  final _form = GlobalKey<FormState>();
  late final BusinessProfile _initial = AppScope.read(context).profile;
  late final _name = TextEditingController(text: _initial.name);
  late final _owner = TextEditingController(text: _initial.owner);
  late final _address = TextEditingController(text: _initial.address);
  late final _phone = TextEditingController(text: _initial.phone);

  @override
  void dispose() {
    for (final c in [_name, _owner, _address, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    AppScope.read(context).setProfile(
      BusinessProfile(
        name: _name.text.trim(),
        owner: _owner.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
      ),
    );
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profil usaha disimpan.')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    InputDecoration deco(String label, IconData icon, {String? helper}) =>
        InputDecoration(
          labelText: label,
          helperText: helper,
          prefixIcon: Icon(icon),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Profil usaha')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: deco(
                'Nama usaha',
                Icons.storefront_rounded,
                helper: 'Tampil di Beranda dan judul pesan nota WA',
              ),
              validator: (v) => (v ?? '').trim().length < 3
                  ? 'Nama usaha minimal 3 huruf'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _owner,
              textCapitalization: TextCapitalization.words,
              decoration: deco('Nama pemilik', Icons.person_rounded),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _address,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 3,
              decoration: deco('Alamat', Icons.place_rounded),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: deco('No. HP / WA', Icons.phone_rounded),
              validator: (v) {
                final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.isEmpty) return null;
                return digits.length < 9 ? 'Nomor HP terlalu pendek' : null;
              },
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Simpan'),
            ),
            const SizedBox(height: 12),
            Text(
              'Logo dan tulisan di gambar nota mengikuti template nota yang '
              'dipakai, jadi tidak ikut berubah.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Panduan singkat pemakaian aplikasi.
class PanduanPage extends StatelessWidget {
  const PanduanPage({super.key});

  static const _topics = [
    (
      Icons.scale_rounded,
      'Menimbang setoran nelayan',
      [
        'Buka tab Timbang, lalu pilih nelayan.',
        'Ketuk komoditas, isi harga per kg, lalu ketik berat dan simpan.',
        'Pilih "Ya, harga sama", "Ya, harga beda", atau "Tidak, selesai" '
            'setiap kali satu timbangan tersimpan.',
        'Atur potongan tabungan bila perlu, lalu Simpan & kirim nota.',
        'Kirim nota sebagai gambar atau chat WA ke nelayan.',
      ],
    ),
    (
      Icons.warning_amber_rounded,
      'Peringatan angka tidak wajar',
      [
        'Berat atau harga yang jauh dari kebiasaan diberi peringatan kuning.',
        'Angka yang sangat tidak masuk akal (mis. salah titik desimal) '
            'diblokir merah, dan aplikasi menawarkan koreksinya.',
      ],
    ),
    (
      Icons.local_shipping_rounded,
      'Mengirim ke pabrik',
      [
        'Buka tab Kirim, cek berat tiap komoditas, lalu isi harga dari pabrik.',
        'Pilih sopir dan tujuan, lalu buat surat jalan.',
        'Margin hari itu = uang dari pabrik − uang dibayar ke nelayan.',
      ],
    ),
    (
      Icons.calendar_month_rounded,
      'Mencatat untuk hari lain',
      [
        'Geser hari dengan tombol ◀ ▶ di bar tanggal, atau ketuk tanggalnya.',
        'Bar berubah kuning bila bukan hari ini; catatan baru masuk ke '
            'tanggal tersebut.',
      ],
    ),
    (
      Icons.savings_rounded,
      'Tabungan nelayan',
      [
        'Potongan tabungan diatur saat menyimpan nota.',
        'Penarikan dilakukan dari tab Nelayan → pilih nelayan → Tarik tabungan.',
      ],
    ),
    (
      Icons.cloud_upload_rounded,
      'Backup data',
      [
        'Profil → Backup & pulihkan → Buat backup & simpan, lalu pilih Drive.',
        'Lakukan paling tidak seminggu sekali.',
        'Di HP baru: unduh file backup, lalu Pulihkan dari file backup.',
      ],
    ),
    (
      Icons.lock_rounded,
      'Kunci PIN',
      [
        'Profil → Kunci PIN → aktifkan dan buat PIN 6 angka.',
        'PIN diminta saat aplikasi dibuka atau ditinggal lebih dari 1 menit.',
        'PIN tidak bisa dipulihkan bila lupa, jadi simpan baik-baik.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Panduan singkat')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          for (final (icon, title, steps) in _topics) ...[
            Card(
              child: ExpansionTile(
                shape: const Border(),
                leading: Icon(icon, color: cs.primary),
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  for (final (i, step) in steps.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '${i + 1}.',
                              style: TextStyle(
                                color: cs.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Expanded(child: Text(step)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Informasi aplikasi dan lisensi.
class TentangPage extends StatelessWidget {
  const TentangPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                gradient: status.heroGradient,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(
                Icons.sailing_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            app.profile.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            'Aplikasi pencatatan pengepul hasil laut · versi $appVersion',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
          const SectionHeader('Fitur utama'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final f in const [
                    'Timbang setoran dengan deteksi angka tidak wajar',
                    'Nota gambar & chat WhatsApp',
                    'Tabungan nelayan',
                    'Pengiriman ke pabrik & margin harian',
                    'Laporan keuangan dan ekspor Excel',
                    'Penyimpanan offline (SQLite), backup, dan kunci PIN',
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: status.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(f)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SectionHeader('Dibuat dengan'),
          Card(
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.flutter_dash_rounded),
                  title: Text('Flutter & Dart'),
                  subtitle: Text('Android dan Web dari satu kode'),
                ),
                const Divider(indent: 16, endIndent: 16),
                const ListTile(
                  leading: Icon(Icons.font_download_rounded),
                  title: Text('Font Plus Jakarta Sans & Kalam'),
                  subtitle: Text('SIL Open Font License'),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.gavel_rounded),
                  title: const Text('Lisensi pustaka'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: app.profile.name,
                    applicationVersion: appVersion,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
