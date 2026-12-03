import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models.dart';

/// Penyimpanan lokal (SQLite) di HP. Semua data transaksi, nelayan, dan
/// tabungan disimpan di sini sehingga tidak hilang saat aplikasi ditutup.
///
/// Komoditas tetap didefinisikan di kode (data master), tabel hanya
/// menyimpan `commodity_id`-nya.
class AppDatabase {
  static const fileName = 'pos_pengepul.db';
  static const _version = 2;

  final Database db;

  AppDatabase._(this.db);

  /// Buka database di penyimpanan aplikasi (Android/iOS) atau
  /// IndexedDB browser (Web).
  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String path = fileName,
  }) async {
    // Di web SQLite dijalankan langsung di halaman (tanpa web worker) agar
    // tidak bergantung pada versi file sqflite_sw.js; data tetap tersimpan
    // di IndexedDB browser.
    final f =
        factory ??
        (kIsWeb ? databaseFactoryFfiWebNoWebWorker : databaseFactory);
    final db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => _createTables(db),
        onUpgrade: (db, from, _) async {
          if (from < 2) await _addVoidColumns(db);
        },
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _createTables(Database db) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE fishers (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          boat TEXT NOT NULL,
          phone TEXT NOT NULL,
          savings INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute('''
        CREATE TABLE inbounds (
          id TEXT PRIMARY KEY,
          fisher_id TEXT NOT NULL REFERENCES fishers(id),
          date INTEGER NOT NULL,
          savings_deposit INTEGER NOT NULL,
          balance_after INTEGER NOT NULL,
          void_at INTEGER,
          void_reason TEXT,
          replaced_by TEXT
        )''')
      ..execute('''
        CREATE TABLE inbound_lines (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          inbound_id TEXT NOT NULL REFERENCES inbounds(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          commodity_id TEXT NOT NULL,
          price INTEGER NOT NULL,
          flagged INTEGER NOT NULL DEFAULT 0
        )''')
      ..execute('''
        CREATE TABLE weighings (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          line_id INTEGER NOT NULL REFERENCES inbound_lines(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          kg REAL NOT NULL
        )''')
      ..execute('''
        CREATE TABLE shipments (
          id TEXT PRIMARY KEY,
          date INTEGER NOT NULL,
          driver TEXT NOT NULL,
          factory TEXT NOT NULL
        )''')
      ..execute('''
        CREATE TABLE shipment_lines (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          shipment_id TEXT NOT NULL REFERENCES shipments(id) ON DELETE CASCADE,
          position INTEGER NOT NULL,
          commodity_id TEXT NOT NULL,
          kg REAL NOT NULL,
          factory_price INTEGER NOT NULL,
          avg_cost INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE savings_ledger (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          fisher_id TEXT NOT NULL REFERENCES fishers(id),
          date INTEGER NOT NULL,
          amount INTEGER NOT NULL,
          type TEXT NOT NULL,
          balance_after INTEGER NOT NULL,
          note TEXT NOT NULL
        )''')
      ..execute('''
        CREATE TABLE settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )''')
      ..execute('CREATE INDEX idx_inbounds_date ON inbounds(date)')
      ..execute('CREATE INDEX idx_shipments_date ON shipments(date)')
      ..execute('CREATE INDEX idx_ledger_fisher ON savings_ledger(fisher_id)');
    await batch.commit(noResult: true);
  }

  /// Versi 2: kolom pembatalan nota.
  static Future<void> _addVoidColumns(Database db) async {
    await db.execute('ALTER TABLE inbounds ADD COLUMN void_at INTEGER');
    await db.execute('ALTER TABLE inbounds ADD COLUMN void_reason TEXT');
    await db.execute('ALTER TABLE inbounds ADD COLUMN replaced_by TEXT');
  }

  Future<void> close() => db.close();

  // ------------------------------------------------------- Backup/pulihkan
  static const backupFormat = 'pos_pengepul-backup';
  static const backupVersion = 2;

  /// Urutan tabel induk → anak (penting saat menyisipkan ulang).
  static const _backupTables = [
    'fishers',
    'inbounds',
    'inbound_lines',
    'weighings',
    'shipments',
    'shipment_lines',
    'savings_ledger',
    'settings',
  ];

  /// Pengaturan yang tidak ikut backup karena milik HP masing-masing: PIN
  /// (agar pemulihan tidak mengunci dengan PIN lama), waktu backup, jadwal
  /// notifikasi, dan pengingat yang sudah ditutup.
  static bool _skipSetting(Object? key) =>
      key is String &&
      (key.startsWith('pin.') ||
          key.startsWith('backup.') ||
          key.startsWith('notify.') ||
          key.startsWith('drive.') ||
          key == 'setup.done' ||
          key.startsWith('reminder.'));

  /// Seluruh isi database sebagai peta yang siap diubah ke JSON.
  Future<Map<String, Object?>> exportData() async {
    final tables = <String, Object?>{};
    for (final t in _backupTables) {
      final rows = await db.query(t);
      tables[t] = [
        for (final r in rows)
          if (t != 'settings' || !_skipSetting(r['key'])) r,
      ];
    }
    return {
      'format': backupFormat,
      'version': backupVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'tables': tables,
    };
  }

  /// Ganti seluruh isi database dengan isi backup (semua atau tidak sama
  /// sekali). Melempar [FormatException] bila file bukan backup aplikasi ini.
  Future<void> importData(Map<String, Object?> data) async {
    if (data['format'] != backupFormat) {
      throw const FormatException('Bukan file backup aplikasi ini.');
    }
    if ((data['version'] as int? ?? 0) > backupVersion) {
      throw const FormatException(
        'Backup dibuat oleh versi aplikasi yang lebih baru.',
      );
    }
    final tables = data['tables'];
    if (tables is! Map ||
        _backupTables.any((t) => tables[t] is! List) ||
        (tables['fishers'] as List).isEmpty) {
      throw const FormatException('Isi backup tidak lengkap atau rusak.');
    }
    await db.transaction((txn) async {
      // Hapus dari tabel anak ke induk, lalu isi dari induk ke anak.
      for (final t in _backupTables.reversed) {
        if (t == 'settings') {
          final keep = await txn.query('settings');
          await txn.delete('settings');
          for (final r in keep.where((r) => _skipSetting(r['key']))) {
            await txn.insert('settings', r);
          }
        } else {
          await txn.delete(t);
        }
      }
      for (final t in _backupTables) {
        for (final row in tables[t] as List) {
          final r = Map<String, Object?>.from(row as Map);
          if (t == 'settings' && _skipSetting(r['key'])) continue;
          await txn.insert(t, r);
        }
      }
    });
  }

  Future<bool> get isEmpty async =>
      Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM fishers'),
      ) ==
      0;

  // ------------------------------------------------------------- Tulis
  Future<void> insertFisher(Fisher f) => db.insert('fishers', _fisherRow(f));

  Future<void> insertInbound(InboundTx tx, {SavingsEntry? deposit}) =>
      db.transaction((txn) async {
        await txn.insert('inbounds', {
          'id': tx.id,
          'fisher_id': tx.fisher.id,
          'date': tx.date.millisecondsSinceEpoch,
          'savings_deposit': tx.savingsDeposit,
          'balance_after': tx.balanceAfter,
        });
        for (var i = 0; i < tx.lines.length; i++) {
          final l = tx.lines[i];
          final lineId = await txn.insert('inbound_lines', {
            'inbound_id': tx.id,
            'position': i,
            'commodity_id': l.commodity.id,
            'price': l.price,
            'flagged': l.flagged ? 1 : 0,
          });
          for (var j = 0; j < l.weighings.length; j++) {
            await txn.insert('weighings', {
              'line_id': lineId,
              'position': j,
              'kg': l.weighings[j],
            });
          }
        }
        if (deposit != null) {
          await txn.insert('savings_ledger', _ledgerRow(deposit));
          await _updateSavings(txn, tx.fisher);
        }
      });

  /// Tandai nota batal, catat pembalikan tabungan bila ada.
  Future<void> voidInbound(InboundTx tx, {SavingsEntry? reversal}) =>
      db.transaction((txn) async {
        await txn.update(
          'inbounds',
          {
            'void_at': tx.voidedAt!.millisecondsSinceEpoch,
            'void_reason': tx.voidReason,
            'replaced_by': tx.replacedBy,
          },
          where: 'id = ?',
          whereArgs: [tx.id],
        );
        if (reversal != null) {
          await txn.insert('savings_ledger', _ledgerRow(reversal));
          await _updateSavings(txn, tx.fisher);
        }
      });

  Future<void> insertShipment(Shipment s) => db.transaction((txn) async {
    await txn.insert('shipments', {
      'id': s.id,
      'date': s.date.millisecondsSinceEpoch,
      'driver': s.driver,
      'factory': s.factory,
    });
    for (var i = 0; i < s.lines.length; i++) {
      final l = s.lines[i];
      await txn.insert('shipment_lines', {
        'shipment_id': s.id,
        'position': i,
        'commodity_id': l.commodity.id,
        'kg': l.kg,
        'factory_price': l.factoryPrice,
        'avg_cost': l.avgCost,
      });
    }
  });

  /// Catat mutasi tabungan (setoran awal / penarikan) dan saldo terbaru.
  Future<void> insertLedger(SavingsEntry e) => db.transaction((txn) async {
    await txn.insert('savings_ledger', _ledgerRow(e));
    await _updateSavings(txn, e.fisher);
  });

  Future<void> setSetting(String key, String value) => db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Semua pengaturan (dibaca lebih dulu untuk data master).
  Future<Map<String, String>> loadSettings() async => {
    for (final r in await db.query('settings'))
      r['key']! as String: r['value']! as String,
  };

  Future<void> deleteSetting(String key) =>
      db.delete('settings', where: 'key = ?', whereArgs: [key]);

  static Future<void> _updateSavings(Transaction txn, Fisher f) => txn.update(
    'fishers',
    {'savings': f.savings},
    where: 'id = ?',
    whereArgs: [f.id],
  );

  static Map<String, Object?> _fisherRow(Fisher f) => {
    'id': f.id,
    'name': f.name,
    'boat': f.boat,
    'phone': f.phone,
    'savings': f.savings,
  };

  static Map<String, Object?> _ledgerRow(SavingsEntry e) => {
    'fisher_id': e.fisher.id,
    'date': e.date.millisecondsSinceEpoch,
    'amount': e.amount,
    'type': e.type.name,
    'balance_after': e.balanceAfter,
    'note': e.note,
  };

  // -------------------------------------------------------------- Baca
  /// Muat seluruh isi database. Urutan daftar: terbaru di depan.
  Future<StoredData> loadAll(List<Commodity> commodities) async {
    final known = {for (final c in commodities) c.id: c};
    // Komoditas yang tidak ada di data master (mis. backup lama) tetap
    // dimuat sebagai komoditas nonaktif, supaya riwayat tidak hilang.
    Commodity byIdOf(Object? id) => known.putIfAbsent(
      id! as String,
      () => Commodity(
        id: id as String,
        name: id,
        category: 'Lainnya',
        buyPrice: 0,
        maxKg: 100,
        active: false,
      ),
    );
    DateTime date(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch(ms! as int);

    final fishers = [
      for (final r in await db.query('fishers', orderBy: 'rowid'))
        Fisher(
          id: r['id']! as String,
          name: r['name']! as String,
          boat: r['boat']! as String,
          phone: r['phone']! as String,
          savings: r['savings']! as int,
        ),
    ];
    final fisherById = {for (final f in fishers) f.id: f};

    final weighings = <int, List<double>>{};
    for (final r in await db.query('weighings', orderBy: 'line_id, position')) {
      weighings
          .putIfAbsent(r['line_id']! as int, () => [])
          .add((r['kg']! as num).toDouble());
    }
    final inboundLines = <String, List<InboundLine>>{};
    for (final r in await db.query(
      'inbound_lines',
      orderBy: 'inbound_id, position',
    )) {
      inboundLines
          .putIfAbsent(r['inbound_id']! as String, () => [])
          .add(
            InboundLine(
              commodity: byIdOf(r['commodity_id']),
              weighings: weighings[r['id']] ?? const [],
              price: r['price']! as int,
              flagged: r['flagged'] == 1,
            ),
          );
    }
    final inbounds = [
      for (final r in await db.query('inbounds', orderBy: 'date DESC, id DESC'))
        InboundTx(
          id: r['id']! as String,
          fisher: fisherById[r['fisher_id']]!,
          date: date(r['date']),
          lines: inboundLines[r['id']] ?? const [],
          savingsDeposit: r['savings_deposit']! as int,
          balanceAfter: r['balance_after']! as int,
          voidedAt: r['void_at'] == null ? null : date(r['void_at']),
          voidReason: r['void_reason'] as String?,
          replacedBy: r['replaced_by'] as String?,
        ),
    ];

    final shipmentLines = <String, List<ShipmentLine>>{};
    for (final r in await db.query(
      'shipment_lines',
      orderBy: 'shipment_id, position',
    )) {
      shipmentLines
          .putIfAbsent(r['shipment_id']! as String, () => [])
          .add(
            ShipmentLine(
              commodity: byIdOf(r['commodity_id']),
              kg: (r['kg']! as num).toDouble(),
              factoryPrice: r['factory_price']! as int,
              avgCost: r['avg_cost']! as int,
            ),
          );
    }
    final shipments = [
      for (final r in await db.query(
        'shipments',
        orderBy: 'date DESC, id DESC',
      ))
        Shipment(
          id: r['id']! as String,
          date: date(r['date']),
          driver: r['driver']! as String,
          factory: r['factory']! as String,
          lines: shipmentLines[r['id']] ?? const [],
        ),
    ];

    final ledger = [
      for (final r in await db.query(
        'savings_ledger',
        orderBy: 'date DESC, id DESC',
      ))
        SavingsEntry(
          fisher: fisherById[r['fisher_id']]!,
          date: date(r['date']),
          amount: r['amount']! as int,
          type: LedgerType.values.byName(r['type']! as String),
          balanceAfter: r['balance_after']! as int,
          note: r['note']! as String,
        ),
    ];

    final settings = {
      for (final r in await db.query('settings'))
        r['key']! as String: r['value']! as String,
    };

    return StoredData(
      fishers: fishers,
      inbounds: inbounds,
      shipments: shipments,
      ledger: ledger,
      settings: settings,
    );
  }
}

/// Isi database yang sudah diubah kembali menjadi objek model.
class StoredData {
  final List<Fisher> fishers;
  final List<InboundTx> inbounds;
  final List<Shipment> shipments;
  final List<SavingsEntry> ledger;
  final Map<String, String> settings;

  const StoredData({
    required this.fishers,
    required this.inbounds,
    required this.shipments,
    required this.ledger,
    required this.settings,
  });
}
