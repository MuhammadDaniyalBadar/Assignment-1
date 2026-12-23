import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../store.dart';
import '../ui.dart';

/// A new bill. Every change to it is saved, so it is still here after a power cut.
class BillScreen extends StatefulWidget {
  const BillScreen(this.app, {super.key});
  final AppState app;
  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  final items = <String, int>{};
  bool udhaar = false;
  final customer = TextEditingController();
  Store get store => widget.app.store;

  @override
  void initState() {
    super.initState();
    final d = store.meta('draft');
    if (d == null) return;
    final j = jsonDecode(d) as Json;
    final known = {for (final m in store.medicines()) m['id']};
    items.addAll(Map<String, int>.from(j['items'] as Map)..removeWhere((k, _) => !known.contains(k)));
    udhaar = j['udhaar'] as bool;
    customer.text = j['customer'] as String;
  }

  @override
  void dispose() {
    customer.dispose();
    super.dispose();
  }

  void change(VoidCallback f) {
    setState(f);
    store.setMeta('draft',
        items.isEmpty ? null : jsonEncode({'items': items, 'udhaar': udhaar, 'customer': customer.text}));
  }

  Future<void> pick(Json m) async {
    final id = m['id'] as String;
    final q = await askQuantity(context, m, initial: items[id] ?? 0, max: m['ok'] as int);
    if (q != null) change(() => items[id] = q);
  }

  Future<void> save() async {
    late String id;
    if (!await guard(context, (_) => id = store.sell(items, udhaar: udhaar, customer: customer.text))) return;
    final b = store.entry(id)['body'];
    setState(() {
      items.clear();
      udhaar = false;
      customer.clear();
    });
    widget.app.changed();
    if (mounted) {
      await ask(context, 'Bill ${b['number']} save ho gaya.\n\nKul: ${rupees(b['total'] as int)}',
          yes: 'Naya bill', no: null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = store.stock();
    final list = MedicineList(
      items: stock,
      tile: (m) {
        final ok = m['ok'] as int, inBill = items[m['id']];
        return ListTile(
          enabled: ok > 0,
          title: Text(m['name'] as String),
          subtitle: Text(ok > 0 ? 'Stock: ${quantity(m, ok)}' : 'Stock khatam'),
          trailing: Text(inBill != null ? quantity(m, inBill) : '${m['pack_size'] == 1 ? '' : 'dabba '}${rupees(m['pack_price'] as int)}'),
          selected: inBill != null,
          onTap: () => pick(m),
        );
      },
    );
    final total = items.entries.fold(0, (a, e) => a + Store.lineAmount(store.medicine(e.key), e.value));
    final cart = _cart(total);
    if (MediaQuery.sizeOf(context).width >= 800) {
      return Row(children: [
        Expanded(flex: 3, child: list),
        const VerticalDivider(width: 1),
        Expanded(flex: 2, child: cart),
      ]);
    }
    return Column(children: [
      Expanded(child: list),
      if (items.isNotEmpty) SizedBox(height: MediaQuery.sizeOf(context).height * .42, child: Card(child: cart)),
    ]);
  }

  Widget _cart(int total) {
    if (items.isEmpty) return const Center(child: Text('Dawa par tap karke bill mein daalein'));
    return Column(children: [
      Expanded(
        child: ListView(children: [
          for (final e in items.entries)
            Builder(builder: (_) {
              final m = store.stock().firstWhere((x) => x['id'] == e.key);
              return ListTile(
                title: Text(m['name'] as String),
                subtitle: Text(quantity(m, e.value)),
                onTap: () => pick(m),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(rupees(Store.lineAmount(m, e.value))),
                  IconButton(
                      tooltip: 'Hatayein',
                      icon: const Icon(Icons.close),
                      onPressed: () => change(() => items.remove(e.key))),
                ]),
              );
            }),
          SwitchListTile(
              title: const Text('Udhaar'), value: udhaar, onChanged: (v) => change(() => udhaar = v)),
          if (udhaar)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: TextField(
                controller: customer,
                decoration: const InputDecoration(labelText: 'Customer ka naam'),
                onChanged: (_) => change(() {}),
              ),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: Text('Kul ${rupees(total)}', style: Theme.of(context).textTheme.titleLarge)),
          FilledButton(onPressed: save, child: const Text('Bill save')),
        ]),
      ),
    ]);
  }
}
