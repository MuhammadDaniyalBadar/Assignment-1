import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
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
  final customerFocus = FocusNode();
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
    customerFocus.dispose();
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
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: C.green, size: 52),
          title: Text(rupees(b['total'] as int),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
          content: Text(tr('Bill {0} save ho gaya', [b['number']]), textAlign: TextAlign.center),
          actionsAlignment: MainAxisAlignment.center,
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(tr('Agla bill')))],
        ),
      );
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
          leading: IconBox(unitIcon(m['unit']), tone: ok > 0 ? Tone.good : Tone.quiet),
          selectedTileColor: C.mint,
          selectedColor: C.ink,
          title: Text(m['name'] as String),
          subtitle: Text(ok > 0 ? tr('Stock: {0}', [quantity(m, ok)]) : tr('Stock khatam')),
          trailing: inBill != null ? Tag(quantity(m, inBill), Tone.look) : Text('${m['pack_size'] == 1 ? '' : tr('dabba ')}${rupees(m['pack_price'] as int)}'),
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
        Expanded(flex: 2, child: Material(color: Colors.white, child: cart)),
      ]);
    }
    return Column(children: [
      Expanded(child: list),
      if (items.isNotEmpty) Container(
          height: MediaQuery.sizeOf(context).height * .42,
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
          ),
          child: Material(type: MaterialType.transparency, child: cart),
        ),
    ]);
  }

  Widget _cart(int total) {
    if (items.isEmpty) return Empty(Icons.point_of_sale, tr('Dawa par tap karke bill mein daalein'));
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
                      tooltip: tr('Hatayein'),
                      icon: const Icon(Icons.close),
                      onPressed: () => change(() => items.remove(e.key))),
                ]),
              );
            }),
          SwitchListTile(
              title: Text(tr('Udhaar')), value: udhaar, onChanged: (v) => change(() => udhaar = v)),
          if (udhaar)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Autocomplete<String>(
                textEditingController: customer,
                focusNode: customerFocus,
                optionsBuilder: (v) => [
                  for (final c in store.customers())
                    if ((c['name'] as String).toLowerCase().contains(v.text.trim().toLowerCase())) c['name'] as String
                ],
                onSelected: (_) => change(() {}),
                fieldViewBuilder: (_, controller, focus, _) => TextField(
                  controller: controller,
                  focusNode: focus,
                  decoration: InputDecoration(labelText: tr('Customer ka naam')),
                  onChanged: (_) => change(() {}),
                ),
              ),
            ),
        ]),
      ),
      Container(
        color: C.deep,
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
        child: Row(children: [
          Expanded(
              child: Text(tr('Kul {0}', [rupees(total)]),
                  style: const TextStyle(
                      color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700, fontFeatures: figures))),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.haldi, foregroundColor: C.ink),
              onPressed: save,
              child: Text(tr('Bill save'))),
        ]),
      ),
    ]);
  }
}
