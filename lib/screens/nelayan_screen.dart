import 'package:flutter/material.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/numpad_sheet.dart';

class NelayanScreen extends StatefulWidget {
  const NelayanScreen({super.key});

  @override
  State<NelayanScreen> createState() => _NelayanScreenState();
}

class _NelayanScreenState extends State<NelayanScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() => addFisherFlow(context);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final status = context.status;
    final q = _search.text.trim().toLowerCase();
    final list = app.fishers
        .where(
          (f) => q.isEmpty || '${f.name} ${f.boat}'.toLowerCase().contains(q),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Nelayan & Tabungan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Nelayan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF15803D), Color(0xFF0F766E)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.savings_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total tabungan ${app.fishers.length} nelayan',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatRupiah(app.totalSavings),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Cari nama atau perahu',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            app.fishers.isEmpty
                ? const EmptyState(
                    icon: Icons.groups_rounded,
                    title: 'Belum ada nelayan',
                    message: 'Ketuk tombol "+ Nelayan" untuk menambahkan.',
                  )
                : const EmptyState(
                    icon: Icons.person_off_rounded,
                    title: 'Tidak ditemukan',
                    message: 'Coba kata kunci lain atau tambah nelayan baru.',
                  ),
          for (final f in list) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FisherDetailPage(fisher: f),
                  ),
                ),
                leading: FisherAvatar(f),
                title: Text(
                  f.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(f.boat),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatRupiah(f.savings),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: status.success,
                        fontFeatures: tabular,
                      ),
                    ),
                    Text('saldo', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class FisherDetailPage extends StatelessWidget {
  final Fisher fisher;

  const FisherDetailPage({super.key, required this.fisher});

  Future<void> _withdraw(BuildContext context) async {
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final balance = fisher.savings;
    final v = await showNumpadSheet(
      context,
      title: 'Tarik tabungan',
      subtitle: 'Saldo ${formatRupiah(balance)}',
      mode: NumpadMode.money,
      confirmLabel: 'Tarik tunai',
      check: (v) => v > balance
          ? AnomalyResult(
              AnomalyLevel.critical,
              'Melebihi saldo ${formatRupiah(balance)}.',
            )
          : const AnomalyResult.ok(),
    );
    if (v == null) return;
    app.withdraw(fisher, v.round());
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Penarikan ${formatRupiah(v)} tercatat. Saldo ${formatRupiah(fisher.savings)}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    final entries = app.ledger.where((e) => e.fisher == fisher).toList();
    final txs = app.inbounds.where((t) => t.fisher == fisher).toList();
    final totalKg = txs.fold(0.0, (s, t) => s + t.totalKg);
    final totalRp = txs.fold(0, (s, t) => s + t.total);

    return Scaffold(
      appBar: AppBar(title: Text(fisher.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    FisherAvatar(fisher, radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        fisher.name,
                        style: TextStyle(
                          color: status.onHero,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${fisher.boat} · ${fisher.phone}',
                  style: TextStyle(
                    color: status.onHero.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Saldo tabungan',
                  style: TextStyle(
                    color: status.onHero.withValues(alpha: 0.78),
                  ),
                ),
                Text(
                  formatRupiah(fisher.savings),
                  style: TextStyle(
                    color: status.onHero,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    fontFeatures: tabular,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: status.hero,
                    disabledBackgroundColor: Colors.white.withValues(
                      alpha: 0.3,
                    ),
                  ),
                  onPressed: fisher.savings > 0
                      ? () => _withdraw(context)
                      : null,
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('Tarik tabungan'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Total setoran',
                  value: formatKg(totalKg),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  label: 'Nilai tangkapan',
                  value: formatRupiahShort(totalRp),
                ),
              ),
            ],
          ),
          const SectionHeader('Mutasi tabungan'),
          Card(
            child: entries.isEmpty
                ? const EmptyState(
                    icon: Icons.savings_outlined,
                    title: 'Belum ada mutasi',
                    message:
                        'Setoran tabungan dari nota akan tercatat di sini.',
                  )
                : Column(
                    children: [
                      for (final e in entries)
                        ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: e.type == LedgerType.deposit
                                  ? status.successContainer
                                  : status.dangerContainer,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              e.type == LedgerType.deposit
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              size: 20,
                              color: e.type == LedgerType.deposit
                                  ? status.success
                                  : cs.error,
                            ),
                          ),
                          title: Text(e.note),
                          subtitle: Text(
                            '${relativeDay(e.date)} · saldo ${formatRupiah(e.balanceAfter)}',
                          ),
                          trailing: Text(
                            '${e.type == LedgerType.deposit ? '+' : '−'}${formatRupiah(e.amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: e.type == LedgerType.deposit
                                  ? status.success
                                  : cs.error,
                              fontFeatures: tabular,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          const SectionHeader('Riwayat setoran tangkapan'),
          Card(
            child: txs.isEmpty
                ? const EmptyState(
                    icon: Icons.scale_outlined,
                    title: 'Belum pernah setor',
                    message: 'Nota timbang nelayan ini akan muncul di sini.',
                  )
                : Column(
                    children: [
                      for (final t in txs)
                        ListTile(
                          title: Text(
                            t.lines.map((l) => l.commodity.name).join(', '),
                          ),
                          subtitle: Text(
                            '${t.id} · ${relativeDay(t.date)} ${formatTime(t.date)} · ${formatKg(t.totalKg)}',
                          ),
                          trailing: Text(
                            formatRupiah(t.total),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: tabular,
                            ),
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

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                fontFeatures: tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet pemilih nelayan (dipakai di layar Timbang).
/// Dialog tambah nelayan baru. Mengembalikan nelayan yang dibuat.
Future<Fisher?> addFisherFlow(BuildContext context) async {
  final app = AppScope.read(context);
  final data = await showDialog<({String name, String boat, String phone})>(
    context: context,
    builder: (_) => const _AddFisherDialog(),
  );
  if (data == null) return null;
  return app.addFisher(name: data.name, boat: data.boat, phone: data.phone);
}

Future<Fisher?> showFisherPicker(BuildContext context) {
  return showModalBottomSheet<Fisher>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _FisherPicker(),
  );
}

class _FisherPicker extends StatefulWidget {
  const _FisherPicker();

  @override
  State<_FisherPicker> createState() => _FisherPickerState();
}

class _FisherPickerState extends State<_FisherPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final list = app.fishers
        .where(
          (f) => '${f.name} ${f.boat}'.toLowerCase().contains(_q.toLowerCase()),
        )
        .toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                labelText: 'Cari nelayan',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primaryContainer,
                    child: Icon(
                      Icons.person_add_alt_1_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: const Text(
                    'Tambah nelayan baru',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onTap: () async {
                    final nav = Navigator.of(context);
                    final f = await addFisherFlow(context);
                    if (f != null) nav.pop(f);
                  },
                ),
                if (app.fishers.isEmpty)
                  const EmptyState(
                    icon: Icons.groups_rounded,
                    title: 'Belum ada nelayan',
                    message: 'Tambahkan nelayan yang setor hari ini.',
                  ),
                for (final f in list)
                  ListTile(
                    onTap: () => Navigator.pop(context, f),
                    leading: FisherAvatar(f),
                    title: Text(
                      f.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${f.boat} · tabungan ${formatRupiah(f.savings)}',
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

class _AddFisherDialog extends StatefulWidget {
  const _AddFisherDialog();

  @override
  State<_AddFisherDialog> createState() => _AddFisherDialogState();
}

class _AddFisherDialogState extends State<_AddFisherDialog> {
  final _name = TextEditingController();
  final _boat = TextEditingController();
  final _phone = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _boat.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty) return;
    Navigator.pop(context, (
      name: _name.text.trim(),
      boat: _boat.text.trim().isEmpty ? '-' : _boat.text.trim(),
      phone: _phone.text.trim().isEmpty ? '-' : _phone.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah nelayan'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Nama nelayan',
                errorText: _tried && _name.text.trim().isEmpty
                    ? 'Nama wajib diisi'
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _boat,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama perahu (KM)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor WhatsApp',
                helperText: 'Untuk kirim nota otomatis',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
