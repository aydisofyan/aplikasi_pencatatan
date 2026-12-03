import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Data master: komoditas (harga acuan & batas wajar), sopir, dan pabrik.
class DataMasterScreen extends StatefulWidget {
  const DataMasterScreen({super.key});

  @override
  State<DataMasterScreen> createState() => _DataMasterScreenState();
}

class _DataMasterScreenState extends State<DataMasterScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this)
    ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _add(AppState app) => switch (_tabs.index) {
    0 => showCommodityForm(context, app),
    1 => _showNameDialog(context, app, app.drivers, 'Tambah sopir'),
    _ => _showNameDialog(context, app, app.factories, 'Tambah pabrik'),
  };

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data master'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Komoditas'),
            Tab(text: 'Sopir'),
            Tab(text: 'Pabrik'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(app),
        icon: const Icon(Icons.add_rounded),
        label: Text(switch (_tabs.index) {
          0 => 'Komoditas',
          1 => 'Sopir',
          _ => 'Pabrik',
        }),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _CommodityList(app: app),
          _NameList(
            app: app,
            list: app.drivers,
            icon: Icons.person_rounded,
            noun: 'sopir',
          ),
          _NameList(
            app: app,
            list: app.factories,
            icon: Icons.factory_rounded,
            noun: 'pabrik',
          ),
        ],
      ),
    );
  }
}

class _CommodityList extends StatelessWidget {
  final AppState app;

  const _CommodityList({required this.app});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = context.status;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
      children: [
        Text(
          'Harga acuan dipakai untuk mengecek salah ketik harga. Batas wajar '
          'dipakai untuk mendeteksi berat yang tidak masuk akal.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 12),
        for (final c in app.commodities) ...[
          Opacity(
            opacity: c.active ? 1 : 0.55,
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
                leading: CommodityIcon(c, size: 42),
                title: Row(
                  children: [
                    Flexible(child: Text(c.name)),
                    if (!c.active) ...[
                      const SizedBox(width: 8),
                      Pill(
                        'Nonaktif',
                        background: cs.surfaceContainerHighest,
                        foreground: cs.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  '${c.category} · acuan ${formatRupiah(c.buyPrice)}/kg\n'
                  'Batas wajar ${formatKg(c.maxKg)} per timbang · '
                  'stok ${formatKg(app.stockOf(c))}',
                ),
                isThreeLine: true,
                trailing: Icon(Icons.edit_rounded, color: status.warning),
                onTap: () => showCommodityForm(context, app, commodity: c),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Form tambah/ubah komoditas di lembar bawah.
Future<void> showCommodityForm(
  BuildContext context,
  AppState app, {
  Commodity? commodity,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _CommodityForm(app: app, commodity: commodity),
);

class _CommodityForm extends StatefulWidget {
  final AppState app;
  final Commodity? commodity;

  const _CommodityForm({required this.app, this.commodity});

  @override
  State<_CommodityForm> createState() => _CommodityFormState();
}

class _CommodityFormState extends State<_CommodityForm> {
  final _form = GlobalKey<FormState>();
  late final _c = widget.commodity;
  late final _name = TextEditingController(text: _c?.name ?? '');
  late final _price = TextEditingController(
    text: _c == null ? '' : '${_c.buyPrice}',
  );
  late final _maxKg = TextEditingController(
    text: _c == null ? '' : formatNumber(_c.maxKg).replaceAll(',', '.'),
  );
  late String _category = _c?.category ?? Commodity.categories.first;
  late bool _active = _c?.active ?? true;

  @override
  void dispose() {
    for (final t in [_name, _price, _maxKg]) {
      t.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final price = int.parse(_price.text);
    final maxKg = double.parse(_maxKg.text.replaceAll(',', '.'));
    final c = _c;
    if (c == null) {
      widget.app.addCommodity(
        name: _name.text,
        category: _category,
        buyPrice: price,
        maxKg: maxKg,
      );
    } else {
      widget.app.updateCommodity(
        c,
        name: _name.text,
        category: _category,
        buyPrice: price,
        maxKg: maxKg,
        active: _active,
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _c == null ? 'Tambah komoditas' : 'Ubah komoditas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama komoditas',
                  hintText: 'mis. Udang Vaname',
                ),
                validator: (v) =>
                    widget.app.commodityNameError(v ?? '', exceptId: _c?.id),
              ),
              const SizedBox(height: 14),
              Text(
                'Kategori',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in Commodity.categories)
                    ChoiceChip(
                      label: Text(k),
                      selected: _category == k,
                      onSelected: (_) => setState(() => _category = k),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Harga acuan',
                        prefixText: 'Rp ',
                        suffixText: '/kg',
                      ),
                      validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                          ? 'Isi harga'
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _maxKg,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Batas wajar',
                        suffixText: 'kg',
                      ),
                      validator: (v) =>
                          (double.tryParse((v ?? '').replaceAll(',', '.')) ??
                                  0) <=
                              0
                          ? 'Isi batas'
                          : null,
                    ),
                  ),
                ],
              ),
              if (_c != null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktif'),
                  subtitle: const Text(
                    'Nonaktif = tidak muncul di Timbang; riwayat & stok tetap ada',
                  ),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NameList extends StatelessWidget {
  final AppState app;
  final List<String> list;
  final IconData icon;
  final String noun;

  const _NameList({
    required this.app,
    required this.list,
    required this.icon,
    required this.noun,
  });

  Future<void> _delete(BuildContext context, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    if (list.length <= 1) {
      messenger.showSnackBar(
        SnackBar(content: Text('Minimal harus ada satu $noun.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus $noun?'),
        content: Text(
          '"$name" tidak akan muncul lagi saat membuat surat jalan. '
          'Surat jalan lama tetap menyimpan nama ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) app.removeListItem(list, name);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
      children: [
        Text(
          'Daftar $noun yang bisa dipilih di menu Kirim ke pabrik.',
          style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (final (i, name) in list.indexed) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(icon, color: cs.primary),
                  title: Text(name),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Ganti nama $name',
                        onPressed: () => _showNameDialog(
                          context,
                          app,
                          list,
                          'Ganti nama $noun',
                          old: name,
                        ),
                        icon: const Icon(Icons.edit_rounded),
                      ),
                      IconButton(
                        tooltip: 'Hapus $name',
                        onPressed: () => _delete(context, name),
                        icon: Icon(Icons.delete_outline, color: cs.error),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Dialog isian satu nama (tambah baru bila [old] null, selain itu ganti).
Future<void> _showNameDialog(
  BuildContext context,
  AppState app,
  List<String> list,
  String title, {
  String? old,
}) => showDialog<void>(
  context: context,
  builder: (_) => _NameDialog(app: app, list: list, title: title, old: old),
);

class _NameDialog extends StatefulWidget {
  final AppState app;
  final List<String> list;
  final String title;
  final String? old;

  const _NameDialog({
    required this.app,
    required this.list,
    required this.title,
    this.old,
  });

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.old ?? '');

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final old = widget.old;
    if (old == null) {
      widget.app.addListItem(widget.list, _name.text);
    } else {
      widget.app.renameListItem(widget.list, old, _name.text);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nama'),
          validator: (v) => widget.app.listNameError(
            widget.list,
            v ?? '',
            except: widget.old,
          ),
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
