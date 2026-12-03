import 'package:flutter/material.dart';

/// Komoditas hasil laut yang dibeli dari nelayan (data master).
///
/// Sengaja bisa diubah di tempat: semua nota menunjuk objek yang sama,
/// jadi mengganti nama komoditas langsung terlihat di riwayat juga.
class Commodity {
  final String id;
  String name;
  String category;
  int buyPrice; // Harga acuan beli ke nelayan per kg
  double maxKg; // Batas wajar satu kali timbang (dipakai deteksi anomali)
  bool active; // Nonaktif = tidak muncul di Timbang, riwayat tetap utuh

  static const categories = [
    'Rajungan',
    'Teri',
    'Udang',
    'Cumi',
    'Ikan',
    'Lainnya',
  ];

  Commodity({
    required this.id,
    required this.name,
    required this.category,
    required this.buyPrice,
    required this.maxKg,
    this.active = true,
  });

  IconData get icon => switch (category) {
    'Rajungan' => Icons.phishing_rounded,
    'Teri' || 'Ikan' => Icons.set_meal_rounded,
    'Udang' => Icons.restaurant_rounded,
    'Cumi' => Icons.water_rounded,
    _ => Icons.inventory_2_rounded,
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'buyPrice': buyPrice,
    'maxKg': maxKg,
    'active': active,
  };

  factory Commodity.fromJson(Map<String, Object?> j) => Commodity(
    id: j['id']! as String,
    name: j['name']! as String,
    category: j['category'] as String? ?? 'Lainnya',
    buyPrice: (j['buyPrice']! as num).toInt(),
    maxKg: (j['maxKg']! as num).toDouble(),
    active: j['active'] as bool? ?? true,
  );
}

class Fisher {
  final String id;
  final String name;
  final String boat;
  final String phone;
  int savings;

  Fisher({
    required this.id,
    required this.name,
    required this.boat,
    required this.phone,
    this.savings = 0,
  });

  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();
}

/// Satu komoditas di nota setoran. Satu nelayan bisa menimbang
/// berkali-kali (beberapa keranjang/blong), semuanya dijumlah di sini.
class InboundLine {
  final Commodity commodity;
  final List<double> weighings; // Berat tiap kali timbang (kg)
  final int price; // Harga per kg yang diisi sendiri saat timbang
  final bool flagged; // true bila ada timbangan yang lolos dengan peringatan

  const InboundLine({
    required this.commodity,
    required this.weighings,
    required this.price,
    this.flagged = false,
  });

  int get count => weighings.length;
  double get kg => weighings.fold(0.0, (s, w) => s + w);
  int get subtotal => (kg * price).round();
}

/// Transaksi masuk (Inbound): nelayan setor tangkapan.
class InboundTx {
  final String id;
  final Fisher fisher;
  final DateTime date;
  final List<InboundLine> lines;
  final int savingsDeposit;
  final int balanceAfter;

  /// Diisi saat nota dibatalkan. Nota batal tidak dihapus: tetap tampil
  /// di riwayat sebagai jejak, tapi tidak dihitung di stok dan laporan.
  DateTime? voidedAt;
  String? voidReason;
  String? replacedBy; // Nomor nota pengganti bila dibatalkan karena koreksi

  InboundTx({
    required this.id,
    required this.fisher,
    required this.date,
    required this.lines,
    required this.savingsDeposit,
    required this.balanceAfter,
    this.voidedAt,
    this.voidReason,
    this.replacedBy,
  });

  bool get isVoided => voidedAt != null;

  int get total => lines.fold(0, (s, l) => s + l.subtotal);
  int get cash => total - savingsDeposit;
  double get totalKg => lines.fold(0.0, (s, l) => s + l.kg);
  int get weighCount => lines.fold(0, (s, l) => s + l.count);
  bool get hasFlag => lines.any((l) => l.flagged);
}

enum LedgerType { deposit, withdrawal }

/// Mutasi tabungan nelayan.
class SavingsEntry {
  final Fisher fisher;
  final DateTime date;
  final int amount;
  final LedgerType type;
  final int balanceAfter;
  final String note;

  const SavingsEntry({
    required this.fisher,
    required this.date,
    required this.amount,
    required this.type,
    required this.balanceAfter,
    required this.note,
  });
}

class ShipmentLine {
  final Commodity commodity;
  final double kg;
  final int factoryPrice;
  final int avgCost; // Harga beli rata-rata stok di gudang

  const ShipmentLine({
    required this.commodity,
    required this.kg,
    required this.factoryPrice,
    required this.avgCost,
  });

  int get revenue => (kg * factoryPrice).round();
}

/// Transaksi keluar (Outbound): pengiriman ke pabrik / cold storage.
class Shipment {
  final String id;
  final DateTime date;
  final String driver;
  final String factory;
  final List<ShipmentLine> lines;

  const Shipment({
    required this.id,
    required this.date,
    required this.driver,
    required this.factory,
    required this.lines,
  });

  int get revenue => lines.fold(0, (s, l) => s + l.revenue);
  double get totalKg => lines.fold(0.0, (s, l) => s + l.kg);
}

enum AnomalyLevel { ok, warning, critical }

class AnomalyResult {
  final AnomalyLevel level;
  final String? message;
  final double? suggestion; // Usulan koreksi, mis. salah titik desimal

  const AnomalyResult(this.level, [this.message, this.suggestion]);
  const AnomalyResult.ok() : this(AnomalyLevel.ok);
}
