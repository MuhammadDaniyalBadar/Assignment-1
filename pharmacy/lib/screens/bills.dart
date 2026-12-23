import 'package:flutter/material.dart';

import '../app_state.dart';
import '../store.dart';
import '../ui.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen(this.app, {super.key});
  final AppState app;
  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  String search = '';

  @override
  Widget build(BuildContext context) {
    final bills = widget.app.store.bills(search: search);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Bill number ya customer'),
          onChanged: (v) => setState(() => search = v),
        ),
      ),
      Expanded(
        child: bills.isEmpty
            ? const Center(child: Text('Koi bill nahi'))
            : ListView.builder(
                itemCount: bills.length,
                itemBuilder: (_, i) {
                  final e = bills[i], b = e['body'] as Json;
                  return ListTile(
                    leading: Icon(e['seq'] == null ? Icons.cloud_upload : Icons.receipt),
                    title: Text('${b['number']}${b['customer'] == '' ? '' : '  ${b['customer']}'}'),
                    subtitle: Text('${dateTime(b['at'] as String)}  ${b['author_name']}  ${b['payment']}'),
                    trailing: Text(rupees(b['total'] as int)),
                    onTap: () => push(context, BillDetail(widget.app, e['id'] as String)),
                  );
                }),
      ),
    ]);
  }
}

/// One bill, and taking medicines back on it.
class BillDetail extends StatefulWidget {
  const BillDetail(this.app, this.id, {super.key});
  final AppState app;
  final String id;
  @override
  State<BillDetail> createState() => _BillDetailState();
}

class _BillDetailState extends State<BillDetail> {
  final back = <String, int>{};
  final damaged = <String>{};

  Future<void> save() async {
    late String id;
    final ok = await guard(
        context,
        (_) => id = widget.app.store.takeBack(widget.id,
            [for (final e in back.entries) ReturnLine(e.key, e.value, damaged: damaged.contains(e.key))]));
    if (!ok) return;
    final b = widget.app.store.entry(id)['body'];
    setState(() {
      back.clear();
      damaged.clear();
    });
    widget.app.changed();
    if (!mounted) return;
    final what = b['payment'] == 'udhaar' ? 'udhaar se kam' : 'customer ko wapas';
    await ask(context, 'Wapsi ${b['number']} save ho gayi.\n\n${rupees(b['total'] as int)} $what karein.',
        yes: 'Theek hai', no: null);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.app.store.entry(widget.id)['body'] as Json;
    return Scaffold(
      appBar: AppBar(title: Text('Bill ${b['number']}')),
      body: ListView(children: [
        ListTile(
          title: Text('Kul ${rupees(b['total'] as int)}  (${b['payment']})'),
          subtitle: Text('${dateTime(b['at'] as String)}  ${b['author_name']}  ${b['customer']}'),
        ),
        const Divider(),
        for (final l in widget.app.store.billLines(widget.id)) _line(l),
      ]),
      bottomNavigationBar: back.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(onPressed: save, child: const Text('Wapsi save')),
              ),
            ),
    );
  }

  Widget _line(Json l) {
    final id = l['medicine_id'] as String;
    final sold = l['sold'] as int, returned = l['returned'] as int;
    final left = sold - returned;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(
        title: Text(l['name'] as String),
        subtitle: Text('${quantity(l, sold)}${returned > 0 ? '  (${quantity(l, returned)} wapas)' : ''}'
            '\n${rupees(l['amount'] as int)}'),
        trailing: left <= 0
            ? const Text('Poora wapas')
            : OutlinedButton(
                onPressed: () async {
                  final q = await askQuantity(context, l, initial: back[id] ?? left, max: left, title: 'Kitni wapas?');
                  if (q != null) setState(() => back[id] = q);
                },
                child: Text(back[id] == null ? 'Wapsi' : 'Wapas: ${quantity(l, back[id]!)}'),
              ),
      ),
      if (back[id] != null)
        CheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Dawa kharab hai, bechne wale stock mein na daalein'),
          value: damaged.contains(id),
          onChanged: (v) => setState(() => v! ? damaged.add(id) : damaged.remove(id)),
        ),
    ]);
  }
}
