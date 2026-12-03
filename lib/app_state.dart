import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import 'package:flutter/material.dart';

import 'data/database.dart';
import 'data/finance.dart';
import 'data/reminders.dart';
import 'format.dart';
import 'models.dart';

/// State aplikasi. Data dipegang di memori agar layar cepat, dan setiap
/// perubahan ikut ditulis ke database SQLite di HP (lihat [open]).
/// Tanpa database (mis. di test), state hanya hidup di memori.
class AppState extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;

  /// Data master komoditas (semua, termasuk yang nonaktif).
  final commodities = _defaultCommodities();

  static List<Commodity> _defaultCommodities() => [
    Commodity(
      id: 'rjA',
      name: 'Rajungan Super (A)',
      category: 'Rajungan',
      buyPrice: 95000,
      maxKg: 30,
    ),
    Commodity(
      id: 'rjB',
      name: 'Rajungan Reguler (B)',
      category: 'Rajungan',
      buyPrice: 62000,
      maxKg: 25,
    ),
    Commodity(
      id: 'trN',
      name: 'Teri Nasi',
      category: 'Teri',
      buyPrice: 42000,
      maxKg: 120,
    ),
    Commodity(
      id: 'trJ',
      name: 'Teri Jengki',
      category: 'Teri',
      buyPrice: 26000,
      maxKg: 150,
    ),
  ];

  /// Komoditas yang bisa dipilih saat menimbang.
  List<Commodity> get activeCommodities =>
      commodities.where((c) => c.active).toList();

  static const _defaultDrivers = ['Cak Rofik', 'Mas Hafid', 'Pak Sutrisno'];
  static const _defaultFactories = [
    'Pabrik Rajungan Gresik',
    'Cold Storage Pasuruan',
    'UD Mina Sejahtera',
  ];
  final drivers = [..._defaultDrivers];
  final factories = [..._defaultFactories];

  final fishers = <Fisher>[];

  /// Nota aktif (yang dihitung di stok dan laporan).
  final inbounds = <InboundTx>[];

  /// Nota yang dibatalkan, disimpan sebagai jejak di riwayat.
  final voidedInbounds = <InboundTx>[];
  final shipments = <Shipment>[];
  final ledger = <SavingsEntry>[];

  final _stockKg = <String, double>{};
  final _stockValue = <String, double>{};
  // Riwayat berat setoran awal — dasar statistik deteksi anomali, lalu
  // ditambah setiap timbangan baru.
  static const _baseHistory = <String, List<double>>{
    'rjA': [6.5, 8.2, 7.0, 9.4, 5.8, 10.1, 7.6, 8.8, 6.9, 9.0, 7.3, 8.5],
    'rjB': [4.2, 5.5, 3.8, 6.1, 4.9, 5.2, 4.4, 6.6, 5.0, 3.9],
    'trN': [22, 30, 18.5, 26, 35, 24, 28.5, 20, 31, 27],
    'trJ': [40, 55, 38, 47, 60, 52, 44, 49, 58, 41],
  };
  final _history = {
    for (final e in _baseHistory.entries) e.key: [...e.value],
  };
  final _lastPrice = <String, int>{};
  int _seq = 1040;

  AppDatabase? _db;
  Future<void> _writes = Future.value();

  /// State di memori saja, berisi data contoh (dipakai test).
  AppState({bool seed = true}) {
    if (seed) _seed();
  }

  /// Buka state yang tersimpan di database. Pada pemakaian pertama
  /// (baru di-install) data masih kosong dan [needsSetup] bernilai true,
  /// sehingga layar sambutan tampil. [demo] langsung mengisi data contoh
  /// (dipakai test).
  static Future<AppState> open(AppDatabase db, {bool demo = false}) async {
    final app = AppState(seed: false).._db = db;
    final settings = await db.loadSettings();
    if (await db.isEmpty && settings['setup.done'] == null) {
      if (demo) {
        app.completeSetup(demo: true);
      } else {
        app.needsSetup = true;
      }
    } else {
      app._applyMaster(settings);
      app._restore(await db.loadAll(app.commodities));
    }
    await app.flush();
    return app;
  }

  /// true = aplikasi baru di-install dan belum melewati layar sambutan.
  bool needsSetup = false;

  /// Selesaikan layar sambutan. [demo] mengisi data contoh untuk mencoba;
  /// selain itu aplikasi mulai kosong (hanya daftar komoditas umum).
  void completeSetup({BusinessProfile? profile, bool demo = false}) {
    if (demo) {
      _seed();
    } else {
      drivers.clear();
      factories.clear();
    }
    _persistMaster();
    if (profile != null) setProfile(profile);
    markSetupDone();
  }

  void markSetupDone() {
    needsSetup = false;
    _persist((db) => db.setSetting('setup.done', '1'));
    notifyListeners();
  }

  /// Tunggu semua penulisan ke database selesai.
  Future<void> flush() => _writes;

  /// Antrekan penulisan ke database (berurutan, tidak memblokir layar).
  void _persist(Future<void> Function(AppDatabase db) write) {
    final db = _db;
    if (db == null) return;
    _writes = _writes.then((_) => write(db)).catchError((
      Object e,
      StackTrace st,
    ) {
      debugPrint('Gagal menyimpan ke database: $e\n$st');
    });
  }

  void _restore(StoredData data) {
    fishers.addAll(data.fishers);
    inbounds.addAll(data.inbounds.where((t) => !t.isVoided));
    voidedInbounds.addAll(data.inbounds.where((t) => t.isVoided));
    shipments.addAll(data.shipments);
    ledger.addAll(data.ledger);

    // Stok & riwayat berat dihitung ulang dari transaksi, urut waktu.
    // Diulang sesuai urutan pencatatan (nomor nota/surat jalan), karena
    // transaksi bisa dicatat untuk tanggal yang sudah lewat.
    int seqOf(String id) => int.tryParse(id.split('-').last) ?? 0;
    final events = <(int, Object)>[
      for (final t in inbounds) (seqOf(t.id), t),
      for (final s in shipments) (seqOf(s.id), s),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, e) in events) {
      if (e is InboundTx) {
        _applyInbound(e.lines);
      } else if (e is Shipment) {
        for (final l in e.lines) {
          _applyShipment(l.commodity, l.kg, l.avgCost);
        }
      }
    }

    final s = data.settings;
    themeMode = ThemeMode.values.asNameMap()[s['theme']] ?? ThemeMode.system;
    lastBackupAt = DateTime.tryParse(s['backup.last'] ?? '');
    dismissedReminders
      ..clear()
      ..addAll(
        (jsonDecode(s['reminder.dismissed'] ?? '[]') as List).cast<String>(),
      );
    shipNotifyAt = _parseTime(s['notify.ship']);
    driveEmail = s['drive.email'];
    driveAuto = s['drive.auto'] == '1';
    lastDriveBackupAt = DateTime.tryParse(s['drive.last'] ?? '');
    backupNotify = s['notify.backup'] == '1';
    profile = BusinessProfile(
      name: s['biz.name'] ?? BusinessProfile.defaultName,
      owner: s['biz.owner'] ?? '',
      address: s['biz.address'] ?? '',
      phone: s['biz.phone'] ?? '',
    );
    _pinSalt = s['pin.salt'];
    _pinHash = s['pin.hash'];
    locked = hasPin;
    for (final c in commodities) {
      final p = int.tryParse(s['price.${c.id}'] ?? '');
      if (p != null) _lastPrice[c.id] = p;
    }
    for (final id in [
      ...inbounds.map((t) => t.id),
      ...shipments.map((s) => s.id),
    ]) {
      final n = int.tryParse(id.split('-').last);
      if (n != null && n >= _seq) _seq = n + 1;
    }
  }

  // ------------------------------------------------------ Backup/pulihkan
  /// Waktu backup terakhir dibuat di HP ini (null = belum pernah).
  DateTime? lastBackupAt;

  AppDatabase get _requireDb =>
      _db ?? (throw StateError('Penyimpanan belum siap.'));

  /// Isi seluruh data sebagai teks JSON untuk disimpan ke Drive/WA/email.
  Future<String> createBackup() async {
    final db = _requireDb;
    await flush();
    final json = jsonEncode(await db.exportData());
    final now = DateTime.now();
    lastBackupAt = now;
    _persist((db) => db.setSetting('backup.last', now.toIso8601String()));
    notifyListeners();
    return json;
  }

  /// Baca ringkasan file backup untuk ditampilkan sebelum dipulihkan.
  /// Melempar [FormatException] bila bukan file backup yang valid.
  static BackupInfo readBackupInfo(String json) {
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      throw const FormatException('File tidak bisa dibaca sebagai backup.');
    }
    if (data is! Map<String, Object?> ||
        data['format'] != AppDatabase.backupFormat ||
        data['tables'] is! Map) {
      throw const FormatException('Bukan file backup aplikasi ini.');
    }
    final tables = data['tables']! as Map;
    int count(String t) => tables[t] is List ? (tables[t] as List).length : 0;
    return BackupInfo(
      createdAt: DateTime.tryParse(data['createdAt'] as String? ?? ''),
      fishers: count('fishers'),
      inbounds: count('inbounds'),
      shipments: count('shipments'),
      data: data,
    );
  }

  /// Ganti seluruh data dengan isi backup, lalu muat ulang tampilan.
  Future<void> restoreBackup(BackupInfo backup) async {
    final db = _requireDb;
    await flush();
    await db.importData(backup.data);
    fishers.clear();
    inbounds.clear();
    voidedInbounds.clear();
    shipments.clear();
    ledger.clear();
    _stockKg.clear();
    _stockValue.clear();
    _lastPrice.clear();
    _history
      ..clear()
      ..addAll({
        for (final e in _baseHistory.entries) e.key: [...e.value],
      });
    _seq = 1040;
    _applyMaster(await db.loadSettings());
    _restore(await db.loadAll(commodities));
    locked = false; // Pemulihan dilakukan saat aplikasi sedang terbuka.
    notifyListeners();
  }

  // ------------------------------------------------------------ Kunci PIN
  // PIN tidak disimpan apa adanya: yang disimpan hanya hash SHA-256 dari
  // garam acak + PIN, sehingga isi database tidak membocorkan PIN.
  String? _pinSalt;
  String? _pinHash;

  /// true = layar kunci sedang tampil.
  bool locked = false;

  bool get hasPin => _pinHash != null;

  static String _hashPin(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  bool verifyPin(String pin) => hasPin && _hashPin(_pinSalt!, pin) == _pinHash;

  /// Pasang atau ganti PIN.
  void setPin(String pin) {
    final rnd = math.Random.secure();
    final salt = base64Url.encode([
      for (var i = 0; i < 16; i++) rnd.nextInt(256),
    ]);
    _pinSalt = salt;
    _pinHash = _hashPin(salt, pin);
    final hash = _pinHash!;
    _persist((db) async {
      await db.setSetting('pin.salt', salt);
      await db.setSetting('pin.hash', hash);
    });
    notifyListeners();
  }

  void clearPin() {
    _pinSalt = null;
    _pinHash = null;
    locked = false;
    _persist((db) async {
      await db.deleteSetting('pin.salt');
      await db.deleteSetting('pin.hash');
    });
    notifyListeners();
  }

  void lock() {
    if (!hasPin || locked) return;
    locked = true;
    notifyListeners();
  }

  /// Buka kunci bila PIN benar.
  bool unlock(String pin) {
    if (!verifyPin(pin)) return false;
    locked = false;
    notifyListeners();
    return true;
  }

  void toggleTheme(Brightness current) => setThemeMode(
    current == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
  );

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    _persist((db) => db.setSetting('theme', mode.name));
    notifyListeners();
  }

  // -------------------------------------------------------- Data master
  // Disimpan sebagai JSON di tabel settings, jadi ikut backup tanpa
  // mengubah struktur tabel.
  void _applyMaster(Map<String, String> s) {
    List<Object?>? list(String key) {
      final raw = s[key];
      if (raw == null) return null;
      final v = jsonDecode(raw);
      return v is List ? v : null;
    }

    commodities
      ..clear()
      ..addAll(
        list('master.commodities')?.map(
              (e) => Commodity.fromJson(Map<String, Object?>.from(e! as Map)),
            ) ??
            _defaultCommodities(),
      );
    drivers
      ..clear()
      ..addAll(list('master.drivers')?.cast<String>() ?? _defaultDrivers);
    factories
      ..clear()
      ..addAll(list('master.factories')?.cast<String>() ?? _defaultFactories);
  }

  void _persistMaster() {
    final c = jsonEncode([for (final x in commodities) x.toJson()]);
    final d = jsonEncode(drivers);
    final f = jsonEncode(factories);
    _persist((db) async {
      await db.setSetting('master.commodities', c);
      await db.setSetting('master.drivers', d);
      await db.setSetting('master.factories', f);
    });
    notifyListeners();
  }

  static String _norm(String s) => s.trim().toLowerCase();

  /// Pesan galat bila nama komoditas kosong atau sudah dipakai.
  String? commodityNameError(String name, {String? exceptId}) {
    if (name.trim().length < 2) return 'Nama minimal 2 huruf';
    final dup = commodities.any(
      (c) => c.id != exceptId && _norm(c.name) == _norm(name),
    );
    return dup ? 'Nama komoditas sudah ada' : null;
  }

  Commodity addCommodity({
    required String name,
    required String category,
    required int buyPrice,
    required double maxKg,
  }) {
    var n = commodities.length + 1;
    while (commodities.any((c) => c.id == 'c$n')) {
      n++;
    }
    final c = Commodity(
      id: 'c$n',
      name: name.trim(),
      category: category,
      buyPrice: buyPrice,
      maxKg: maxKg,
    );
    commodities.add(c);
    _persistMaster();
    return c;
  }

  void updateCommodity(
    Commodity c, {
    required String name,
    required String category,
    required int buyPrice,
    required double maxKg,
    required bool active,
  }) {
    c
      ..name = name.trim()
      ..category = category
      ..buyPrice = buyPrice
      ..maxKg = maxKg
      ..active = active;
    _persistMaster();
  }

  /// Pesan galat untuk nama sopir/pabrik baru atau yang diganti.
  String? listNameError(List<String> list, String name, {String? except}) {
    if (name.trim().length < 2) return 'Nama minimal 2 huruf';
    final dup = list.any((e) => e != except && _norm(e) == _norm(name));
    return dup ? 'Nama sudah ada' : null;
  }

  /// Tambah, ganti nama, atau hapus sopir/pabrik. Surat jalan lama tetap
  /// menyimpan nama aslinya, jadi riwayat tidak ikut berubah.
  void addListItem(List<String> list, String name) {
    list.add(name.trim());
    _persistMaster();
  }

  void renameListItem(List<String> list, String old, String name) {
    final i = list.indexOf(old);
    if (i < 0) return;
    list[i] = name.trim();
    _persistMaster();
  }

  /// Minimal satu sopir dan satu pabrik harus tersisa.
  bool removeListItem(List<String> list, String name) {
    if (list.length <= 1) return false;
    list.remove(name);
    _persistMaster();
    return true;
  }

  // ------------------------------------------------ Backup Google Drive
  /// Akun Google yang terhubung untuk backup otomatis (null = belum).
  String? driveEmail;
  bool driveAuto = false;
  DateTime? lastDriveBackupAt;

  void setDriveAccount(String? email) {
    driveEmail = email;
    _persist(
      (db) => email == null
          ? db.deleteSetting('drive.email')
          : db.setSetting('drive.email', email),
    );
    notifyListeners();
  }

  void setDriveAuto(bool on) {
    driveAuto = on;
    _persist((db) => db.setSetting('drive.auto', on ? '1' : '0'));
    notifyListeners();
  }

  void recordDriveBackup(DateTime at) {
    lastDriveBackupAt = at;
    _persist((db) => db.setSetting('drive.last', at.toIso8601String()));
    notifyListeners();
  }

  // ------------------------------------------------ Pengingat & notifikasi
  /// Kunci pengingat yang sudah ditutup pengguna.
  final dismissedReminders = <String>{};

  /// Jam pengingat harian "kirim ke pabrik" di HP (null = mati).
  TimeOfDay? shipNotifyAt;

  /// Pengingat backup mingguan (Minggu malam) di HP.
  bool backupNotify = false;

  static TimeOfDay? _parseTime(String? v) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(v ?? '');
    if (m == null) return null;
    return TimeOfDay(hour: int.parse(m[1]!), minute: int.parse(m[2]!));
  }

  /// Pengingat yang berlaku sekarang dan belum ditutup.
  List<Reminder> remindersAt(DateTime now) => buildReminders(
    this,
    now,
  ).where((r) => !dismissedReminders.contains(r.key)).toList();

  void dismissReminder(String key) {
    dismissedReminders.add(key);
    // Simpan secukupnya; kunci lama tidak akan muncul lagi.
    final keep = dismissedReminders.toList();
    if (keep.length > 60) {
      dismissedReminders
        ..clear()
        ..addAll(keep.sublist(keep.length - 60));
    }
    final json = jsonEncode(dismissedReminders.toList());
    _persist((db) => db.setSetting('reminder.dismissed', json));
    notifyListeners();
  }

  void restoreReminders() {
    dismissedReminders.clear();
    _persist((db) => db.setSetting('reminder.dismissed', '[]'));
    notifyListeners();
  }

  void setShipNotify(TimeOfDay? at) {
    shipNotifyAt = at;
    final v = at == null
        ? ''
        : '${at.hour}:${at.minute.toString().padLeft(2, '0')}';
    _persist((db) => db.setSetting('notify.ship', v));
    notifyListeners();
  }

  void setBackupNotify(bool on) {
    backupNotify = on;
    _persist((db) => db.setSetting('notify.backup', on ? '1' : '0'));
    notifyListeners();
  }

  // ------------------------------------------------------- Profil usaha
  /// Identitas usaha, dipakai di Beranda, pesan WA, dan nama file.
  BusinessProfile profile = const BusinessProfile();

  void setProfile(BusinessProfile p) {
    profile = p;
    _persist((db) async {
      await db.setSetting('biz.name', p.name);
      await db.setSetting('biz.owner', p.owner);
      await db.setSetting('biz.address', p.address);
      await db.setSetting('biz.phone', p.phone);
    });
    notifyListeners();
  }

  // ---------------------------------------------------------------- Stok
  double stockOf(Commodity c) => _stockKg[c.id] ?? 0;
  double get totalStockKg => _stockKg.values.fold(0.0, (a, b) => a + b);

  /// Harga beli rata-rata tertimbang dari stok yang ada di gudang.
  int avgCostOf(Commodity c) {
    final kg = stockOf(c);
    if (kg <= 0.0001) return c.buyPrice;
    return (_stockValue[c.id]! / kg).round();
  }

  // ------------------------------------------------------ Hari kerja
  /// Hari yang sedang dicatat. Semua transaksi baru masuk ke tanggal ini,
  /// dan ringkasan di Beranda/Kirim dihitung untuk tanggal ini.
  /// Selalu kembali ke hari ini setiap aplikasi dibuka.
  DateTime workDay = dateOnly(DateTime.now());

  bool get isWorkDayToday => isSameDay(workDay, DateTime.now());

  void setWorkDay(DateTime day) {
    workDay = dateOnly(day);
    notifyListeners();
  }

  void shiftWorkDay(int days) =>
      setWorkDay(DateTime(workDay.year, workDay.month, workDay.day + days));

  /// Waktu pencatatan: jam sekarang pada hari kerja yang dipilih.
  DateTime stamp() {
    final now = DateTime.now();
    if (isWorkDayToday) return now;
    return DateTime(
      workDay.year,
      workDay.month,
      workDay.day,
      now.hour,
      now.minute,
      now.second,
    );
  }

  // ------------------------------------------------ Ringkasan hari kerja
  Iterable<InboundTx> get dayInbounds =>
      inbounds.where((t) => isSameDay(t.date, workDay));
  Iterable<Shipment> get dayShipments =>
      shipments.where((s) => isSameDay(s.date, workDay));
  int get dayPurchase => purchaseOn(workDay);
  double get dayKg => dayInbounds.fold(0.0, (s, t) => s + t.totalKg);
  int get dayDeposits => dayInbounds.fold(0, (s, t) => s + t.savingsDeposit);
  int get dayMargin => marginOn(workDay);

  /// Sisipkan agar daftar tetap urut dari tanggal terbaru.
  static void _insertByDate<T>(
    List<T> list,
    T item,
    DateTime Function(T) dateOf,
  ) {
    final d = dateOf(item);
    final i = list.indexWhere((e) => !dateOf(e).isAfter(d));
    list.insert(i < 0 ? list.length : i, item);
  }

  // ------------------------------------------------- Margin harian (konsep)
  // Rumus sesuai konsep: Total uang dari pabrik − Total uang yang
  // dibayarkan ke nelayan pada hari yang sama = Margin keuntungan.
  int revenueOn(DateTime day) => shipments
      .where((s) => isSameDay(s.date, day))
      .fold(0, (sum, s) => sum + s.revenue);
  int purchaseOn(DateTime day) => inbounds
      .where((t) => isSameDay(t.date, day))
      .fold(0, (sum, t) => sum + t.total);
  int marginOn(DateTime day) => revenueOn(day) - purchaseOn(day);
  int get totalSavings => fishers.fold(0, (s, f) => s + f.savings);

  /// Perhitungan laporan keuangan (hari, bulan, tahun).
  FinanceCalculator get finance {
    // Setoran tabungan dari nota batal beserta pembaliknya tidak dihitung.
    final voided = {for (final t in voidedInbounds) t.id};
    bool fromVoided(SavingsEntry e) {
      final parts = e.note.split(' ');
      return parts.length == 3 &&
          (e.note.startsWith('Potong nota ') ||
              e.note.startsWith('Batal nota ')) &&
          voided.contains(parts.last);
    }

    return FinanceCalculator(
      inbounds: inbounds,
      shipments: shipments,
      ledger: ledger.where((e) => !fromVoided(e)).toList(),
    );
  }

  // ------------------------------------------------- Batal & koreksi nota
  static const voidReasons = [
    'Salah timbang',
    'Salah harga',
    'Salah nelayan',
    'Nota dobel',
    'Nelayan batal setor',
  ];

  /// Nota batal yang digantikan oleh [tx] (bila [tx] hasil koreksi).
  InboundTx? correctionSource(InboundTx tx) {
    for (final v in voidedInbounds) {
      if (v.replacedBy == tx.id) return v;
    }
    return null;
  }

  /// Alasan nota tidak bisa dibatalkan / dikoreksi, atau null bila bisa.
  /// Stok tidak boleh minus (barang sudah dikirim ke pabrik) dan tabungan
  /// nelayan tidak boleh minus (setoran tabungan sudah ditarik).
  String? changeBlocker(
    InboundTx old, {
    Fisher? newFisher,
    List<InboundLine> newLines = const [],
    int newDeposit = 0,
  }) {
    final delta = <Commodity, double>{};
    for (final l in old.lines) {
      delta[l.commodity] = (delta[l.commodity] ?? 0) - l.kg;
    }
    for (final l in newLines) {
      delta[l.commodity] = (delta[l.commodity] ?? 0) + l.kg;
    }
    for (final e in delta.entries) {
      if (stockOf(e.key) + e.value < -0.001) {
        return 'Stok ${e.key.name} tinggal ${formatKg(stockOf(e.key))}, '
            'sebagian sudah dikirim ke pabrik.';
      }
    }
    final sameFisher = newFisher == null || newFisher == old.fisher;
    final oldFisherAfter =
        old.fisher.savings - old.savingsDeposit + (sameFisher ? newDeposit : 0);
    if (oldFisherAfter < 0) {
      return 'Tabungan ${old.fisher.name} tinggal '
          '${formatRupiah(old.fisher.savings)}, sudah ada yang ditarik.';
    }
    return null;
  }

  /// Batalkan nota: stok dan tabungan dikembalikan, nota tetap tercatat
  /// sebagai "dibatalkan" beserta alasannya.
  void voidInbound(InboundTx tx, String reason, {String? replacedBy}) {
    if (tx.isVoided || !inbounds.contains(tx)) return;
    for (final l in tx.lines) {
      final id = l.commodity.id;
      final remaining = stockOf(l.commodity) - l.kg;
      _stockKg[id] = remaining < 0.001 ? 0 : remaining;
      final value = (_stockValue[id] ?? 0) - l.subtotal;
      _stockValue[id] = remaining < 0.001 || value < 0 ? 0 : value;
    }
    SavingsEntry? reversal;
    if (tx.savingsDeposit > 0) {
      tx.fisher.savings -= tx.savingsDeposit;
      reversal = SavingsEntry(
        fisher: tx.fisher,
        date: DateTime.now(),
        amount: tx.savingsDeposit,
        type: LedgerType.withdrawal,
        balanceAfter: tx.fisher.savings,
        note: 'Batal nota ${tx.id}',
      );
      _insertByDate(ledger, reversal, (e) => e.date);
    }
    tx
      ..voidedAt = DateTime.now()
      ..voidReason = reason
      ..replacedBy = replacedBy;
    inbounds.remove(tx);
    _insertByDate(voidedInbounds, tx, (t) => t.date);
    _persist((db) => db.voidInbound(tx, reversal: reversal));
    notifyListeners();
  }

  /// Koreksi nota: buat nota baru (tanggal tetap seperti nota lama), lalu
  /// batalkan nota lama dengan keterangan "diganti nota baru".
  InboundTx replaceInbound(
    InboundTx old, {
    required Fisher fisher,
    required List<InboundLine> lines,
    required int savingsDeposit,
  }) {
    final fresh = addInbound(
      fisher: fisher,
      lines: lines,
      savingsDeposit: savingsDeposit,
      at: old.date,
    );
    voidInbound(old, 'Dikoreksi', replacedBy: fresh.id);
    return fresh;
  }

  // ------------------------------------------------------ Deteksi anomali
  /// "Sistem cerdas" di proses timbang: membandingkan berat input dengan
  /// distribusi riwayat setoran (skor-z) dan batas fisik per komoditas,
  /// lalu mengusulkan koreksi bila terindikasi salah titik desimal.
  AnomalyResult checkWeight(Commodity c, double kg) {
    if (kg <= 0) {
      return const AnomalyResult(
        AnomalyLevel.critical,
        'Berat harus lebih dari 0 kg.',
      );
    }
    final h = _history[c.id] ?? const <double>[];
    if (h.length < 5) {
      return kg > c.maxKg
          ? AnomalyResult(
              AnomalyLevel.critical,
              'Melebihi batas wajar ${formatKg(c.maxKg)} per setoran.',
            )
          : const AnomalyResult.ok();
    }
    final mean = h.reduce((a, b) => a + b) / h.length;
    final variance =
        h.map((x) => (x - mean) * (x - mean)).reduce((a, b) => a + b) /
        h.length;
    final sd = math.max(math.sqrt(variance), mean * 0.25);
    final z = (kg - mean) / sd;
    final avgText = 'Rata-rata setoran: ${formatKg(mean)}';

    if (kg > c.maxKg || z >= 3) {
      final tenth = kg / 10;
      final suggestion = (tenth - mean).abs() <= 2 * sd
          ? double.parse(tenth.toStringAsFixed(2))
          : null;
      final reason = kg > c.maxKg
          ? 'Melebihi batas wajar ${formatKg(c.maxKg)} per setoran.'
          : 'Jauh di atas kebiasaan (skor-z ${formatNumber(double.parse(z.toStringAsFixed(1)))}).';
      return AnomalyResult(
        AnomalyLevel.critical,
        '$reason $avgText.',
        suggestion,
      );
    }
    if (z >= 2) {
      return AnomalyResult(
        AnomalyLevel.warning,
        'Lebih berat dari biasanya. $avgText.',
      );
    }
    if (kg < mean / 8) {
      final times10 = kg * 10;
      final suggestion = (times10 - mean).abs() <= 2 * sd ? times10 : null;
      return AnomalyResult(
        AnomalyLevel.warning,
        'Jauh lebih ringan dari biasanya — cek titik desimal. $avgText.',
        suggestion,
      );
    }
    return const AnomalyResult.ok();
  }

  // ------------------------------------------------------ Harga beli
  /// Harga per kg terakhir yang diisi pengepul (null = belum pernah diisi).
  int? lastPriceOf(Commodity c) => _lastPrice[c.id];

  void setLastPrice(Commodity c, int price) {
    _lastPrice[c.id] = price;
    _persist((db) => db.setSetting('price.${c.id}', '$price'));
    notifyListeners();
  }

  /// Cek salah ketik harga (kelebihan/kekurangan nol) terhadap harga acuan:
  /// harga terakhir yang diisi, atau harga standar komoditas.
  AnomalyResult checkPrice(Commodity c, double price) {
    if (price <= 0) {
      return const AnomalyResult(AnomalyLevel.critical, 'Harga harus diisi.');
    }
    final ref = (_lastPrice[c.id] ?? c.buyPrice).toDouble();
    final ratio = price / ref;
    final refText = 'Harga acuan ${formatRupiah(ref)}/kg';
    if (ratio >= 3 || ratio <= 1 / 3) {
      double? suggestion;
      for (final f in [10.0, 0.1, 100.0, 0.01]) {
        final cand = price / f;
        if (cand / ref > 0.67 && cand / ref < 1.5) {
          suggestion = cand.roundToDouble();
        }
      }
      return AnomalyResult(
        AnomalyLevel.critical,
        'Jauh dari harga biasanya — cek jumlah nol. $refText.',
        suggestion,
      );
    }
    if (ratio > 1.3 || ratio < 0.7) {
      return AnomalyResult(
        AnomalyLevel.warning,
        'Berbeda lebih dari 30% dari biasanya. $refText.',
      );
    }
    return const AnomalyResult.ok();
  }

  // ------------------------------------------------------------ Transaksi
  String _nextId(String prefix) => '$prefix-${_seq++}';

  InboundTx addInbound({
    required Fisher fisher,
    required List<InboundLine> lines,
    required int savingsDeposit,
    DateTime? at,
  }) {
    final date = at ?? stamp();
    _applyInbound(lines);
    final id = _nextId('NT');
    SavingsEntry? deposit;
    if (savingsDeposit > 0) {
      fisher.savings += savingsDeposit;
      deposit = SavingsEntry(
        fisher: fisher,
        date: date,
        amount: savingsDeposit,
        type: LedgerType.deposit,
        balanceAfter: fisher.savings,
        note: 'Potong nota $id',
      );
      _insertByDate(ledger, deposit, (e) => e.date);
    }
    final tx = InboundTx(
      id: id,
      fisher: fisher,
      date: date,
      lines: lines,
      savingsDeposit: savingsDeposit,
      balanceAfter: fisher.savings,
    );
    _insertByDate(inbounds, tx, (t) => t.date);
    _persist((db) => db.insertInbound(tx, deposit: deposit));
    notifyListeners();
    return tx;
  }

  void _applyInbound(List<InboundLine> lines) {
    for (final l in lines) {
      final id = l.commodity.id;
      _stockKg[id] = stockOf(l.commodity) + l.kg;
      _stockValue[id] = (_stockValue[id] ?? 0) + l.subtotal;
      _history.putIfAbsent(id, () => []).addAll(l.weighings);
    }
  }

  void _applyShipment(Commodity c, double kg, int avgCost) {
    final remaining = stockOf(c) - kg;
    _stockKg[c.id] = remaining < 0.001 ? 0 : remaining;
    _stockValue[c.id] = remaining < 0.001 ? 0 : remaining * avgCost;
  }

  Shipment addShipment({
    required String driver,
    required String factory,
    required List<({Commodity commodity, double kg, int price})> items,
    DateTime? at,
  }) {
    final lines = <ShipmentLine>[];
    for (final it in items) {
      final c = it.commodity;
      final avg = avgCostOf(c);
      final kg = math.min(it.kg, stockOf(c));
      lines.add(
        ShipmentLine(
          commodity: c,
          kg: kg,
          factoryPrice: it.price,
          avgCost: avg,
        ),
      );
      _applyShipment(c, kg, avg);
    }
    final s = Shipment(
      id: _nextId('SJ'),
      date: at ?? stamp(),
      driver: driver,
      factory: factory,
      lines: lines,
    );
    _insertByDate(shipments, s, (x) => x.date);
    _persist((db) => db.insertShipment(s));
    notifyListeners();
    return s;
  }

  void withdraw(Fisher f, int amount) {
    f.savings -= amount;
    final e = SavingsEntry(
      fisher: f,
      date: stamp(),
      amount: amount,
      type: LedgerType.withdrawal,
      balanceAfter: f.savings,
      note: 'Penarikan tunai',
    );
    _insertByDate(ledger, e, (x) => x.date);
    _persist((db) => db.insertLedger(e));
    notifyListeners();
  }

  Fisher addFisher({
    required String name,
    required String boat,
    required String phone,
  }) {
    final f = Fisher(
      id: 'F${fishers.length + 1}',
      name: name,
      boat: boat,
      phone: phone,
    );
    fishers.add(f);
    _persist((db) => db.insertFisher(f));
    notifyListeners();
    return f;
  }

  // ------------------------------------------------- Template WA Gateway
  String inboundMessage(InboundTx t) {
    final b = StringBuffer()
      ..writeln('*NOTA SETORAN — ${profile.name.toUpperCase()}*')
      ..writeln('${t.id} · ${formatDateTime(t.date)}');
    final source = correctionSource(t);
    if (source != null) {
      b.writeln('_Koreksi dari nota ${source.id} (nota lama dibatalkan)_');
    }
    b
      ..writeln()
      ..writeln('Yth. ${t.fisher.name} (${t.fisher.boat})');
    for (final l in t.lines) {
      b.writeln(
        '• ${l.commodity.name}: ${l.count}x timbang'
        ' (${l.weighings.map(formatNumber).join(' + ')})'
        ' = ${formatKg(l.kg)} × ${formatRupiah(l.price)}'
        ' = ${formatRupiah(l.subtotal)}',
      );
    }
    b
      ..writeln()
      ..writeln(
        'Jumlah timbangan: ${t.weighCount} kali · Total ${formatKg(t.totalKg)}',
      )
      ..writeln('Nota: ${formatRupiah(t.total)}')
      ..writeln('Masuk Tabungan: ${formatRupiah(t.savingsDeposit)}')
      ..writeln('Tunai Diterima: *${formatRupiah(t.cash)}*')
      ..writeln('Saldo Tabungan Anda saat ini: ${formatRupiah(t.balanceAfter)}')
      ..writeln()
      ..write('Terima kasih, semoga berkah melautnya.');
    return b.toString();
  }

  String shipmentMessage(Shipment s) {
    final b = StringBuffer()
      ..writeln('*SURAT JALAN — ${profile.name.toUpperCase()}*')
      ..writeln('${s.id} · ${formatDateTime(s.date)}')
      ..writeln()
      ..writeln('Dikirim:');
    for (final l in s.lines) {
      b.writeln('• ${l.commodity.name}: ${formatKg(l.kg)}');
    }
    b
      ..writeln('Total: ${formatKg(s.totalKg)}')
      ..writeln()
      ..writeln('Sopir: ${s.driver}')
      ..writeln('Tujuan: ${s.factory}')
      ..writeln()
      ..write('Mohon disiapkan pembayarannya.');
    return b.toString();
  }

  // --------------------------------------------------------------- Seed
  void _seed() {
    fishers.addAll([
      Fisher(
        id: 'F1',
        name: 'Budi Santoso',
        boat: 'KM Barokah Jaya',
        phone: '0812-0000-1101',
        savings: 1400000,
      ),
      Fisher(
        id: 'F2',
        name: 'Hasan Basri',
        boat: 'KM Sumber Rejeki',
        phone: '0812-0000-1102',
        savings: 1050000,
      ),
      Fisher(
        id: 'F3',
        name: 'Sulaiman',
        boat: 'KM Bintang Laut',
        phone: '0812-0000-1103',
        savings: 720000,
      ),
      Fisher(
        id: 'F4',
        name: 'Abdul Rahman',
        boat: 'KM Putra Bahari',
        phone: '0812-0000-1104',
        savings: 2050000,
      ),
      Fisher(
        id: 'F5',
        name: 'Musleh',
        boat: 'KM Al-Ikhlas',
        phone: '0812-0000-1105',
        savings: 315000,
      ),
      Fisher(
        id: 'F6',
        name: 'Saiful Anam',
        boat: 'KM Mina Makmur',
        phone: '0812-0000-1106',
      ),
    ]);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    for (final f in fishers) {
      _persist((db) => db.insertFisher(f));
    }
    for (final f in fishers.where((f) => f.savings > 0)) {
      final e = SavingsEntry(
        fisher: f,
        date: today.subtract(const Duration(days: 14)),
        amount: f.savings,
        type: LedgerType.deposit,
        balanceAfter: f.savings,
        note: 'Saldo awal',
      );
      ledger.add(e);
      _persist((db) => db.insertLedger(e));
    }

    InboundLine line(String id, List<double> weighings) {
      final c = commodities.firstWhere((c) => c.id == id);
      return InboundLine(commodity: c, weighings: weighings, price: c.buyPrice);
    }

    _seedHistory(today);

    // Kemarin: setoran pagi lalu dikirim semua ke pabrik sore harinya.
    addInbound(
      fisher: fishers[1],
      lines: [
        line('rjA', [7.8, 6.4]),
        line('trN', [24, 21.5]),
      ],
      savingsDeposit: 100000,
      at: yesterday.add(const Duration(hours: 6, minutes: 20)),
    );
    addInbound(
      fisher: fishers[3],
      lines: [
        line('rjB', [5.4]),
        line('trJ', [46, 52]),
      ],
      savingsDeposit: 0,
      at: yesterday.add(const Duration(hours: 7, minutes: 5)),
    );
    addShipment(
      driver: 'Cak Rofik',
      factory: 'Pabrik Rajungan Gresik',
      items: [
        (commodity: commodities[0], kg: 14.2, price: 112000),
        (commodity: commodities[1], kg: 5.4, price: 74000),
        (commodity: commodities[2], kg: 45.5, price: 50000),
        (commodity: commodities[3], kg: 98, price: 31000),
      ],
      at: yesterday.add(const Duration(hours: 17, minutes: 30)),
    );

    // Hari ini (Pak Budi sengaja belum setor, untuk demo alur konsep).
    addInbound(
      fisher: fishers[2],
      lines: [
        line('rjA', [8.4, 7.2, 6.6]),
        line('rjB', [4.6]),
      ],
      savingsDeposit: 100000,
      at: today.add(const Duration(hours: 5, minutes: 50)),
    );
    addInbound(
      fisher: fishers[4],
      lines: [
        line('trN', [27.5, 22]),
      ],
      savingsDeposit: 50000,
      at: today.add(const Duration(hours: 6, minutes: 35)),
    );
    addInbound(
      fisher: fishers[3],
      lines: [
        line('rjA', [9.1]),
        line('trJ', [52, 47.5]),
      ],
      savingsDeposit: 0,
      at: today.add(const Duration(hours: 7, minutes: 10)),
    );
  }

  /// Data contoh ±5 bulan ke belakang agar grafik keuangan bulanan dan
  /// tahunan langsung terisi. Tiap hari melaut: beberapa nelayan setor pagi,
  /// sore semua stok dikirim ke pabrik. Tanpa potongan tabungan agar saldo
  /// nelayan tetap sesuai contoh di konsep.
  void _seedHistory(DateTime today) {
    final rnd = math.Random(7);
    const ranges = {
      'rjA': (5.5, 10.5),
      'rjB': (3.5, 6.5),
      'trN': (18.0, 34.0),
      'trJ': (38.0, 60.0),
    };
    double weight(String id) {
      final (lo, hi) = ranges[id]!;
      return ((lo + rnd.nextDouble() * (hi - lo)) * 10).round() / 10;
    }

    int roundTo500(double v) => (v / 500).round() * 500;

    for (var back = 150; back >= 2; back--) {
      if (rnd.nextDouble() < 0.25) continue; // tidak melaut (cuaca/libur)
      final day = DateTime(today.year, today.month, today.day - back);
      // Harga ikut musim: naik-turun pelan sepanjang bulan.
      final season = 1 + 0.08 * math.sin(back / 9);
      final setor = 1 + rnd.nextInt(3);
      for (var i = 0; i < setor; i++) {
        final ids = [...ranges.keys]..shuffle(rnd);
        addInbound(
          fisher: fishers[rnd.nextInt(fishers.length)],
          lines: [
            for (final id in ids.take(1 + rnd.nextInt(2)))
              InboundLine(
                commodity: commodities.firstWhere((c) => c.id == id),
                weighings: [
                  for (var w = 0; w <= rnd.nextInt(3); w++) weight(id),
                ],
                price: roundTo500(
                  commodities.firstWhere((c) => c.id == id).buyPrice * season,
                ),
              ),
          ],
          savingsDeposit: 0,
          at: day.add(Duration(hours: 5 + i, minutes: rnd.nextInt(50))),
        );
      }
      addShipment(
        driver: drivers[rnd.nextInt(drivers.length)],
        factory: factories[rnd.nextInt(factories.length)],
        items: [
          for (final c in commodities)
            if (stockOf(c) > 0)
              (
                commodity: c,
                kg: stockOf(c),
                price: roundTo500(
                  avgCostOf(c) * (1.15 + rnd.nextDouble() * 0.12),
                ),
              ),
        ],
        at: day.add(const Duration(hours: 17)),
      );
    }
  }
}

/// Identitas usaha pengepul.
class BusinessProfile {
  static const defaultName = 'Pengepul Kaduara Barat';

  final String name;
  final String owner;
  final String address;
  final String phone;

  const BusinessProfile({
    this.name = defaultName,
    this.owner = '',
    this.address = '',
    this.phone = '',
  });

  /// Inisial untuk avatar, mis. "Pengepul Kaduara Barat" → "KB".
  String get initials {
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && w.toLowerCase() != 'pengepul')
        .toList();
    final source = words.isEmpty ? name.split(' ') : words;
    return source.take(2).map((w) => w[0].toUpperCase()).join();
  }

  /// Versi aman untuk nama file, mis. "Pengepul_Kaduara_Barat".
  String get fileSlug => name
      .trim()
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Ringkasan isi file backup.
class BackupInfo {
  final DateTime? createdAt;
  final int fishers;
  final int inbounds;
  final int shipments;
  final Map<String, Object?> data;

  const BackupInfo({
    required this.createdAt,
    required this.fishers,
    required this.inbounds,
    required this.shipments,
    required this.data,
  });
}

/// Menyediakan [AppState] ke seluruh widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  /// Membaca state dan ikut rebuild saat state berubah.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Membaca state tanpa berlangganan (untuk callback).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
