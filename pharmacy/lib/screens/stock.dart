import 'package:flutter/material.dart';

import '../app_state.dart';
import '../store.dart';
import '../ui.dart';

class StockScreen extends StatelessWidget {
  const StockScreen(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final owner = app.store.isOwner;
    final red = Theme.of(context).colorScheme.error;
    return Scaffold(
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              onPressed: () => editMedicine(context, app),
              icon: const Icon(Icons.add),
              label: const Text('Nayi dawa'))
          : null,
      body: MedicineList(
        items: app.store.stock(),
        tile: (m) {
          final ok = m['ok'] as int, expired = m['expired'] as int, damaged = m['damaged'] as int;
          return ListTile(
            title: Text(m['name'] as String),
            subtitle: Text([
              if (m['company'] != '') m['company'],
              'dabba ${rupees(m['pack_price'] as int)}',
              if (expired != 0) 'expire: $expired',
              if (damaged != 0) 'kharab: $damaged',
            ].join('  ')),
            trailing: Text(quantity(m, ok), style: TextStyle(fontSize: 15, color: ok <= 0 ? red : null)),
            onTap: owner ? () => push(context, MedicineDetail(app, m['id'] as String)) : null,
          );
        },
      ),
    );
  }
}

Future<String?> editMedicine(BuildContext context, AppState app, [Json? m]) =>
    showDialog<String>(context: context, builder: (_) => _MedicineForm(app, m));

class _MedicineForm extends StatefulWidget {
  const _MedicineForm(this.app, this.m);
  final AppState app;
  final Json? m;
  @override
  State<_MedicineForm> createState() => _MedicineFormState();
}

class _MedicineFormState extends State<_MedicineForm> {
  late final name = TextEditingController(text: widget.m?['name'] as String?);
  late final company = TextEditingController(text: widget.m?['company'] as String?);
  late final pack = TextEditingController(text: '${widget.m?['pack_size'] ?? ''}');
  late final price = TextEditingController(
      text: widget.m == null ? '' : rupees(widget.m!['pack_price'] as int).replaceAll(RegExp('[Rs ,]'), ''));
  late String unit = widget.m?['unit'] as String? ?? 'goli';

  @override
  void dispose() {
    for (final c in [name, company, pack, price]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    late String id;
    final ok = await guard(
        context,
        (_) => id = widget.app.store.saveMedicine(
            id: widget.m?['id'] as String?,
            name: name.text,
            company: company.text,
            unit: unit,
            packSize: int.tryParse(pack.text) ?? 0,
            packPrice: parsePaisa(price.text) ?? 0));
    if (!ok) return;
    widget.app.changed();
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.m == null ? 'Nayi dawa' : 'Dawa badlein'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
            const SizedBox(height: 2),
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Naam')),
            TextField(controller: company, decoration: const InputDecoration(labelText: 'Company')),
            DropdownButtonFormField(
              initialValue: unit,
              decoration: const InputDecoration(labelText: 'Sab se chhoti unit'),
              items: [
                for (final u in ['goli', 'capsule', 'bottle', 'sachet', 'injection', 'tube', 'piece'])
                  DropdownMenuItem(value: u, child: Text(u))
              ],
              onChanged: (v) => setState(() => unit = v!),
            ),
            NumberField(pack, 'Ek dabbe mein kitni $unit'),
            NumberField(price, 'Poore dabbe ki bechne ki qeemat (Rs)', decimal: true),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Rehne dein')),
          FilledButton(onPressed: save, child: const Text('Save')),
        ],
      );
}

class MedicineDetail extends StatefulWidget {
  const MedicineDetail(this.app, this.id, {super.key});
  final AppState app;
  final String id;
  @override
  State<MedicineDetail> createState() => _MedicineDetailState();
}

class _MedicineDetailState extends State<MedicineDetail> {
  Future<void> count(Json m, Json b) async {
    final r = await showDialog<(int, String)>(context: context, builder: (_) => _CountDialog(m, b));
    if (r == null || !mounted) return;
    if (await guard(
        context, (c) => widget.app.store.count(b['id'] as String, r.$1, r.$2, confirmed: c))) {
      widget.app.changed();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.app.store.medicine(widget.id);
    final batches = widget.app.store.batches(widget.id);
    return Scaffold(
      appBar: AppBar(title: Text(m['name'] as String), actions: [
        IconButton(
            tooltip: 'Dawa badlein',
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await editMedicine(context, widget.app, m);
              if (mounted) setState(() {});
            }),
      ]),
      body: ListView(children: [
        const ListTile(title: Text('Batch, jo pehle bikega wo upar')),
        if (batches.isEmpty) const ListTile(title: Text('Abhi koi maal nahi aaya')),
        for (final b in batches)
          ListTile(
            title: Text('Expiry ${b['expiry']}${b['batch_no'] == '' ? '' : '  Batch ${b['batch_no']}'}'),
            subtitle: Text('${quantity(m, b['ok'] as int)}'
                '${b['damaged'] == 0 ? '' : '  kharab: ${b['damaged']}'}  ${b['distributor']}'),
            trailing: OutlinedButton(onPressed: () => count(m, b), child: const Text('Ginti')),
          ),
      ]),
    );
  }
}

class _CountDialog extends StatefulWidget {
  const _CountDialog(this.m, this.b);
  final Json m, b;
  @override
  State<_CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends State<_CountDialog> {
  final qty = TextEditingController(), reason = TextEditingController();

  @override
  void dispose() {
    qty.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Asal ginti'),
        content: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
          Text('App mein ${widget.b['ok']} ${widget.m['unit']} hai. '
              'Pehle sab device Sync kar lein, warna baqi bill baad mein phir se katenge.'),
          NumberField(qty, 'Haath se gini hui ${widget.m['unit']}', autofocus: true),
          TextField(controller: reason, decoration: const InputDecoration(labelText: 'Wajah')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Rehne dein')),
          FilledButton(
              onPressed: () {
                final n = int.tryParse(qty.text);
                if (n != null) Navigator.pop(context, (n, reason.text));
              },
              child: const Text('Save')),
        ],
      );
}
