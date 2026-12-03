import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/day_bar.dart';
import '../widgets/numpad_sheet.dart';
import 'nelayan_screen.dart';
import 'nota_page.dart';
import 'timbang_sesi_page.dart';

/// ALUR INBOUND: pilih nelayan → timbang komoditas berkali-kali dengan harga
/// per kg yang diisi sendiri (numpad + deteksi anomali) → nota dijumlah
/// → potong tabungan → simpan & kirim nota WA.
class TimbangScreen extends StatefulWidget {
  final VoidCallback? onDone;

  /// Bila diisi, layar dipakai untuk mengoreksi nota ini: isinya dimuat,
  /// dan saat disimpan nota lama dibatalkan lalu diganti nota baru.
  final InboundTx? editing;

  const TimbangScreen({super.key, this.onDone, this.editing});

  @override
  State<TimbangScreen> createState() => _TimbangScreenState();
}

class _TimbangScreenState extends State<TimbangScreen> {
  Fisher? _fisher;
  final _lines = <InboundLine>[];
  bool _saveToSavings = false;
  int _deposit = 0;

  int get _total => _lines.fold(0, (s, l) => s + l.subtotal);
  int get _weighCount => _lines.fold(0, (s, l) => s + l.count);
  double get _totalKg => _lines.fold(0.0, (s, l) => s + l.kg);
  int get _effectiveDeposit => _saveToSavings ? math.min(_deposit, _total) : 0;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _fisher = e.fisher;
      _lines.addAll(e.lines);
      _saveToSavings = e.savingsDeposit > 0;
      _deposit = e.savingsDeposit;
    }
  }

  Future<void> _pickFisher() async {
    final f = await showFisherPicker(context);
    if (f != null) setState(() => _fisher = f);
  }

  /// Buka sesi timbang untuk satu komoditas. Semua timbangan komoditas itu
  /// (dengan harga yang bisa berbeda-beda) diedit bersama, lalu hasilnya —
  /// satu baris per harga — menggantikan baris lama di nota.
  Future<void> _weigh(Commodity c) async {
    final existing = _lines.where((l) => l.commodity.id == c.id).toList();
    final result = await Navigator.of(context).push<List<InboundLine>>(
      MaterialPageRoute(
        builder: (_) =>
            TimbangSesiPage(commodity: c, fisher: _fisher, existing: existing),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      final at = _lines.indexWhere((l) => l.commodity.id == c.id);
      _lines.removeWhere((l) => l.commodity.id == c.id);
      _lines.insertAll(at < 0 ? _lines.length : at, result);
    });
  }

  Future<void> _customDeposit() async {
    final total = _total;
    final v = await showNumpadSheet(
      context,
      title: 'Nominal tabungan',
      subtitle: 'Maksimal ${formatRupiah(total)} (total nota)',
      mode: NumpadMode.money,
      initial: _deposit > 0 ? _deposit.toDouble() : null,
      check: (v) => v > total
          ? AnomalyResult(
              AnomalyLevel.critical,
              'Melebihi total nota ${formatRupiah(total)}.',
            )
          : const AnomalyResult.ok(),
    );
    if (v != null) setState(() => _deposit = v.round());
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kosongkan nota?'),
        content: const Text(
          'Semua timbangan yang belum disimpan akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (ok == true) _clear();
  }

  void _clear() => setState(() {
    _lines.clear();
    _fisher = null;
    _saveToSavings = false;
    _deposit = 0;
  });

  Future<void> _save() async {
    final app = AppScope.read(context);
    final fisher = _fisher!;
    final old = widget.editing;
    if (old != null) {
      final blocker = app.changeBlocker(
        old,
        newFisher: fisher,
        newLines: _lines,
        newDeposit: _effectiveDeposit,
      );
      if (blocker != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Koreksi tidak bisa disimpan. $blocker')),
        );
        return;
      }
      final fresh = app.replaceInbound(
        old,
        fisher: fisher,
        lines: List.of(_lines),
        savingsDeposit: _effectiveDeposit,
      );
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => NotaPage(tx: fresh, justSaved: true)),
      );
      return;
    }
    final tx = app.addInbound(
      fisher: fisher,
      lines: List.of(_lines),
      savingsDeposit: _effectiveDeposit,
    );
    _clear();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NotaPage(tx: tx, justSaved: true)),
    );
    if (mounted) widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.editing == null
              ? 'Timbang Setoran'
              : 'Koreksi ${widget.editing!.id}',
        ),
        actions: [
          if (_lines.isNotEmpty || _fisher != null)
            IconButton(
              tooltip: 'Kosongkan nota',
              onPressed: _reset,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                if (widget.editing == null)
                  const DayBar()
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: status.warningContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_note_rounded,
                          color: status.onWarningContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Mengoreksi nota ${widget.editing!.id} '
                            '(${formatDateTime(widget.editing!.date)}). '
                            'Saat disimpan, nota lama dibatalkan dan diganti '
                            'nota baru dengan tanggal yang sama.',
                            style: TextStyle(color: status.onWarningContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                StepLabel(1, 'Nelayan yang setor', done: _fisher != null),
                _fisher == null
                    ? OutlinedButton.icon(
                        onPressed: _pickFisher,
                        icon: const Icon(Icons.person_search_rounded),
                        label: const Text('Pilih nelayan'),
                      )
                    : Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(
                            14,
                            6,
                            6,
                            6,
                          ),
                          leading: FisherAvatar(_fisher!),
                          title: Text(
                            _fisher!.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${_fisher!.boat}\nTabungan ${formatRupiah(_fisher!.savings)}',
                          ),
                          isThreeLine: true,
                          trailing: TextButton(
                            onPressed: _pickFisher,
                            child: const Text('Ganti'),
                          ),
                        ),
                      ),

                StepLabel(
                  2,
                  'Pilih komoditas lalu timbang',
                  done: _lines.isNotEmpty,
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: app.activeCommodities.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 112,
                  ),
                  itemBuilder: (context, i) {
                    final c = app.activeCommodities[i];
                    final last = app.lastPriceOf(c);
                    final ofC = _lines.where((l) => l.commodity.id == c.id);
                    final inNota = ofC.isEmpty
                        ? null
                        : (
                            count: ofC.fold(0, (s, l) => s + l.count),
                            kg: ofC.fold(0.0, (s, l) => s + l.kg),
                          );
                    return Semantics(
                      button: true,
                      label: 'Timbang ${c.name}',
                      excludeSemantics: true,
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _weigh(c),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CommodityIcon(c, size: 36),
                                    const Spacer(),
                                    Icon(
                                      Icons.add_circle_rounded,
                                      color: cs.primary,
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  inNota != null
                                      ? '${inNota.count}x · ${formatKg(inNota.kg)}'
                                      : last == null
                                      ? 'Harga belum diisi'
                                      : 'Terakhir ${formatRupiah(last)}/kg',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: inNota != null
                                        ? cs.primary
                                        : cs.onSurfaceVariant,
                                    fontWeight: inNota != null
                                        ? FontWeight.w700
                                        : null,
                                    fontSize: 13,
                                    fontFeatures: tabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                StepLabel(3, 'Nota ($_weighCount kali timbang)'),
                Card(
                  child: _lines.isEmpty
                      ? const EmptyState(
                          icon: Icons.scale_rounded,
                          title: 'Nota masih kosong',
                          message: 'Ketuk komoditas di atas, isi harga per kg, lalu timbang.',
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < _lines.length; i++)
                              ListTile(
                                contentPadding: const EdgeInsets.fromLTRB(
                                  14,
                                  4,
                                  4,
                                  4,
                                ),
                                onTap: () => _weigh(_lines[i].commodity),
                                leading: CommodityIcon(
                                  _lines[i].commodity,
                                  size: 40,
                                ),
                                title: Text(
                                  _lines[i].commodity.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${_lines[i].count}x timbang: ${_lines[i].weighings.map(formatNumber).join(' + ')} kg',
                                      style: const TextStyle(
                                        fontFeatures: tabular,
                                      ),
                                    ),
                                    Text(
                                      '${formatKg(_lines[i].kg)} × ${formatRupiah(_lines[i].price)}',
                                      style: const TextStyle(
                                        fontFeatures: tabular,
                                      ),
                                    ),
                                    Text(
                                      formatRupiah(_lines[i].subtotal),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                        fontFeatures: tabular,
                                      ),
                                    ),
                                    if (_lines[i].flagged)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Pill(
                                          'Ditandai anomali',
                                          icon: Icons.warning_amber_rounded,
                                          background: status.warningContainer,
                                          foreground: status.onWarningContainer,
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: IconButton(
                                  tooltip: 'Hapus ${_lines[i].commodity.name}',
                                  onPressed: () =>
                                      setState(() => _lines.removeAt(i)),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: cs.error,
                                  ),
                                ),
                              ),
                            const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                10,
                                16,
                                12,
                              ),
                              child: Column(
                                children: [
                                  InfoRow(
                                    'Jumlah timbangan',
                                    '$_weighCount kali',
                                  ),
                                  InfoRow('Total berat', formatKg(_totalKg)),
                                  InfoRow(
                                    'Jumlah harga',
                                    formatRupiah(_total),
                                    emphasize: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),

                if (_lines.isNotEmpty) ...[
                  const StepLabel(4, 'Tabungan nelayan'),
                  _SavingsCard(
                    fisher: _fisher,
                    total: _total,
                    enabled: _saveToSavings,
                    deposit: _effectiveDeposit,
                    onToggle: (v) => setState(() {
                      _saveToSavings = v;
                      if (v && _deposit == 0) {
                        _deposit = math.min(100000, _total);
                      }
                    }),
                    onPick: (v) => setState(() => _deposit = v),
                    onCustom: _customDeposit,
                  ),
                ],
              ],
            ),
          ),
          _SummaryBar(
            saveLabel: widget.editing == null
                ? 'Simpan & kirim nota WA'
                : 'Simpan koreksi',
            total: _total,
            deposit: _effectiveDeposit,
            hint: _fisher == null
                ? 'Pilih nelayan terlebih dahulu'
                : _lines.isEmpty
                ? 'Tambahkan minimal 1 timbangan'
                : null,
            onSave: _save,
          ),
        ],
      ),
    );
  }
}

class _SavingsCard extends StatelessWidget {
  final Fisher? fisher;
  final int total;
  final bool enabled;
  final int deposit;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onPick;
  final VoidCallback onCustom;

  const _SavingsCard({
    required this.fisher,
    required this.total,
    required this.enabled,
    required this.deposit,
    required this.onToggle,
    required this.onPick,
    required this.onCustom,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    int round1000(double v) => (v / 1000).round() * 1000;
    final options = <(String, int)>[
      ('Rp 50 rb', 50000),
      ('Rp 100 rb', 100000),
      ('10%', round1000(total * 0.1)),
      ('20%', round1000(total * 0.2)),
    ].where((o) => o.$2 > 0 && o.$2 <= total).toList();

    return Card(
      child: Column(
        children: [
          SwitchListTile(
            value: enabled,
            onChanged: onToggle,
            secondary: Icon(Icons.savings_rounded, color: status.success),
            title: const Text(
              'Sisihkan ke tabungan',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              fisher == null
                  ? 'Dipotong dari total nota'
                  : 'Saldo sekarang ${formatRupiah(fisher!.savings)}',
            ),
          ),
          if (enabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in options)
                        ChoiceChip(
                          label: Text(o.$1),
                          selected: deposit == o.$2,
                          onSelected: (_) => onPick(o.$2),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.dialpad_rounded, size: 18),
                        label: const Text('Atur nominal'),
                        onPressed: onCustom,
                      ),
                    ],
                  ),
                  if (fisher != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: status.successContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Saldo setelah setor: ${formatRupiah(fisher!.savings + deposit)}',
                        style: TextStyle(
                          color: status.onSuccessContainer,
                          fontWeight: FontWeight.w600,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (!enabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                'Bantu nelayan menabung, bukan berutang (kasbon).',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryBar extends StatelessWidget {
  final int total;
  final int deposit;
  final String? hint;
  final VoidCallback onSave;
  final String saveLabel;

  const _SummaryBar({
    required this.saveLabel,
    required this.total,
    required this.deposit,
    required this.hint,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    return Material(
      color: cs.surface,
      elevation: 12,
      shadowColor: Colors.black38,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (total > 0) ...[
              InfoRow('Total nota', formatRupiah(total)),
              if (deposit > 0)
                InfoRow(
                  'Masuk tabungan',
                  '− ${formatRupiah(deposit)}',
                  valueColor: status.success,
                ),
              InfoRow(
                'Tunai diterima nelayan',
                formatRupiah(total - deposit),
                emphasize: true,
              ),
              const SizedBox(height: 8),
            ],
            if (hint != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  hint!,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: hint == null ? onSave : null,
                icon: const Icon(Icons.send_rounded),
                label: Text(saveLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
