import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/numpad_sheet.dart';

/// Satu kali timbang: berat + harga per kg yang berlaku untuk timbangan itu.
typedef _Entry = ({double kg, int price, bool flagged});

/// Sesi timbang satu komoditas untuk satu nelayan, mengikuti kebiasaan di
/// lapangan: harga bisa berbeda tiap timbangan (mis. timbangan pertama
/// 36 kg × 21.000, ikan berikutnya kualitasnya beda → 21 kg × 20.000).
///
/// Alur: isi harga → timbang → "Ada timbangan lagi?" (harga sama / harga
/// beda / selesai). Hasilnya dikelompokkan per harga menjadi baris nota.
///
/// Mengembalikan daftar [InboundLine] (satu per harga), atau null bila batal.
class TimbangSesiPage extends StatefulWidget {
  final Commodity commodity;
  final Fisher? fisher;
  final List<InboundLine> existing;

  const TimbangSesiPage({
    super.key,
    required this.commodity,
    this.fisher,
    this.existing = const [],
  });

  @override
  State<TimbangSesiPage> createState() => _TimbangSesiPageState();
}

class _TimbangSesiPageState extends State<TimbangSesiPage> {
  final _buf = NumpadBuffer(NumpadMode.weight);
  late final List<_Entry> _entries = [
    for (final l in widget.existing)
      for (final w in l.weighings) (kg: w, price: l.price, flagged: l.flagged),
  ];
  int? _price; // Harga untuk timbangan berikutnya
  bool _dirty = false;

  Commodity get c => widget.commodity;
  double get _totalKg => _entries.fold(0.0, (s, e) => s + e.kg);
  int get _total => _entries.fold(0, (s, e) => s + (e.kg * e.price).round());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _price ??= _entries.isNotEmpty
        ? _entries.last.price
        : AppScope.read(context).lastPriceOf(c);
  }

  /// Kelompokkan timbangan per harga (urutan harga sesuai pertama muncul).
  List<InboundLine> _grouped() {
    final byPrice = <int, List<_Entry>>{};
    for (final e in _entries) {
      byPrice.putIfAbsent(e.price, () => []).add(e);
    }
    return [
      for (final MapEntry(key: price, value: list) in byPrice.entries)
        InboundLine(
          commodity: c,
          weighings: [for (final e in list) e.kg],
          price: price,
          flagged: list.any((e) => e.flagged),
        ),
    ];
  }

  Future<int?> _askPrice({int? initial, String? title}) async {
    final app = AppScope.read(context);
    final v = await showNumpadSheet(
      context,
      title: title ?? 'Harga per kg',
      subtitle: '${c.name} · isi harga sesuai kualitas ikan',
      mode: NumpadMode.money,
      initial: initial?.toDouble(),
      check: (v) => app.checkPrice(c, v),
      confirmLabel: 'Pakai harga ini',
    );
    if (v == null) return null;
    app.setLastPrice(c, v.round());
    return v.round();
  }

  Future<void> _changePrice() async {
    final p = await _askPrice(
      initial: _price,
      title: 'Harga timbangan ke-${_entries.length + 1}',
    );
    if (p != null) {
      setState(() {
        _price = p;
        _dirty = true;
      });
    }
  }

  /// Ubah harga timbangan yang sudah tercatat (koreksi).
  Future<void> _editEntryPrice(int i) async {
    final p = await _askPrice(
      initial: _entries[i].price,
      title: 'Harga timbangan ke-${i + 1}',
    );
    if (p == null) return;
    setState(() {
      final e = _entries[i];
      _entries[i] = (kg: e.kg, price: p, flagged: e.flagged);
      _dirty = true;
    });
  }

  Future<void> _saveWeighing() async {
    final app = AppScope.read(context);
    final kg = _buf.value;
    final r = app.checkWeight(c, kg);
    if (kg <= 0 || r.level == AnomalyLevel.critical) return;
    if (_price == null) {
      final p = await _askPrice(
        title: 'Harga timbangan ke-${_entries.length + 1}',
      );
      if (p == null || !mounted) return;
      _price = p;
    }
    final price = _price!;
    setState(() {
      _entries.add((kg: kg, price: price, flagged: r.level != AnomalyLevel.ok));
      _buf.clear();
      _dirty = true;
    });

    final next = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.scale_rounded, color: context.status.success),
        title: Text('Timbangan ke-${_entries.length} tersimpan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${formatKg(kg)} × ${formatRupiah(price)} = ${formatRupiah(kg * price)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(
              'Sementara: ${_entries.length} kali timbang · ${formatKg(_totalKg)} · ${formatRupiah(_total)}',
            ),
            const SizedBox(height: 14),
            Text(
              'Ada timbangan lagi?',
              style: Theme.of(ctx).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actionsOverflowDirection: VerticalDirection.up,
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'done'),
            child: const Text('Tidak, selesai'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'other'),
            child: const Text('Ya, harga beda'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'same'),
            child: Text('Ya, harga sama (${formatRupiah(price)})'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (next) {
      case 'done':
        _finish();
      case 'other':
        await _changePrice();
    }
  }

  void _finish() => Navigator.pop(context, _grouped());

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan timbangan?'),
        content: const Text(
          'Perubahan di halaman ini belum dimasukkan ke nota.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lanjut timbang'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final result = _buf.value > 0
        ? app.checkWeight(c, _buf.value)
        : const AnomalyResult.ok();
    final blocked = result.level == AnomalyLevel.critical;
    final next = _entries.length + 1;
    final groups = _grouped();

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Timbang ${c.name}'),
              if (widget.fisher != null)
                Text(
                  widget.fisher!.name,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
            ],
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daftar timbangan (${_entries.length})',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (_entries.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Belum ada. Isi harga, lalu ketik berat timbangan pertama di bawah.',
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                            ),
                          for (var i = 0; i < _entries.length; i++)
                            InkWell(
                              onTap: () => _editEntryPrice(i),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Timbangan ${i + 1}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                        Text(
                                          '${formatKg(_entries[i].kg)} × ${formatRupiah(_entries[i].price)}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: tabular,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    formatRupiah(
                                      _entries[i].kg * _entries[i].price,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: tabular,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hapus timbangan ${i + 1}',
                                    onPressed: () => setState(() {
                                      _entries.removeAt(i);
                                      _dirty = true;
                                    }),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: cs.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (_entries.isNotEmpty) ...[
                            const Divider(),
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rekap per harga',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  for (final g in groups)
                                    InfoRow(
                                      '${g.count}x · ${formatKg(g.kg)} × ${formatRupiah(g.price)}',
                                      formatRupiah(g.subtotal),
                                    ),
                                  const SizedBox(height: 4),
                                  InfoRow(
                                    'Total ${_entries.length}x · ${formatKg(_totalKg)}',
                                    formatRupiah(_total),
                                    emphasize: true,
                                  ),
                                  Text(
                                    'Ketuk timbangan untuk mengoreksi harganya.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Panel input timbangan berikutnya
            Material(
              color: cs.surface,
              elevation: 12,
              shadowColor: Colors.black38,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: SafeArea(
                top: false,
                // Di layar pendek panel bisa di-scroll. `reverse` membuat
                // tombol angka & simpan selalu terlihat saat peringatan
                // anomali muncul (yang tergeser justru bagian atas panel).
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.8,
                  ),
                  child: SingleChildScrollView(
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ValueField(
                          label: 'Harga timbangan ke-$next (per kg)',
                          value: _price == null
                              ? 'Isi harga'
                              : '${formatRupiah(_price!)}/kg',
                          missing: _price == null,
                          onTap: _changePrice,
                        ),
                        const SizedBox(height: 8),
                        NumpadDisplay(
                          buffer: _buf,
                          label: 'Berat ke-$next',
                          fontSize: 34,
                          caption: _price != null && _buf.value > 0
                              ? '× ${formatRupiah(_price!)} = ${formatRupiah(_buf.value * _price!)}'
                              : null,
                        ),
                        if (result.level != AnomalyLevel.ok)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: AnomalyBanner(
                              result: result,
                              onUseSuggestion: (v) =>
                                  setState(() => _buf.set(v)),
                            ),
                          ),
                        const SizedBox(height: 10),
                        NumpadKeys(
                          mode: NumpadMode.weight,
                          keyHeight: 48,
                          onKey: (k) => setState(() => _buf.press(k)),
                          onClear: () => setState(_buf.clear),
                        ),
                        if (blocked) const BlockedNotice(),
                        Row(
                          children: [
                            if (_entries.isNotEmpty ||
                                widget.existing.isNotEmpty) ...[
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _buf.isEmpty ? _finish : null,
                                  child: const Text('Selesai'),
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: _buf.value > 0 && !blocked
                                    ? _saveWeighing
                                    : null,
                                icon: const Icon(Icons.add_rounded),
                                label: Text('Simpan timbangan ke-$next'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
