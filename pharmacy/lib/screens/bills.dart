import 'package:flutter/material.dart';

import '../app_state.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: TextField(
          decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: tr('Bill number ya customer')),
          onChanged: (v) => setState(() => search = v),
        ),
      ),
      Expanded(
        child: bills.isEmpty
            ? Empty(Icons.receipt_long, tr('Koi bill nahi'))
            : Material(
                color: Colors.white,
                child: ListView.separated(
                separatorBuilder: (_, _) => const Divider(indent: 74),
                itemCount: bills.length,
                itemBuilder: (_, i) {
                  final e = bills[i], b = e['body'] as Json;
                  return ListTile(
                    leading: IconBox(b['payment'] == 'udhaar' ? Icons.menu_book : Icons.receipt_long,
                        tone: b['payment'] == 'udhaar' ? Tone.look : Tone.good),
                    title: Text('${b['number']}${b['customer'] == '' ? '' : '  ${b['customer']}'}'),
                    subtitle: Text('${dateTime(b['at'] as String)}  ${tr(b['author_name'] as String)}  ${tr(b['payment'] as String)}'),
                    trailing: Text(rupees(b['total'] as int)),
                    onTap: () => push(context, BillDetail(widget.app, e['id'] as String)),
                  );
                })),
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
    final what = b['payment'] == 'udhaar' ? tr('udhaar se kam') : tr('customer ko wapas');
    await ask(context, tr('Wapsi {0} save ho gayi.\n\n{1} {2} karein.', [b['number'], rupees(b['total'] as int), what]),
        yes: tr('Theek hai'), canRefuse: false);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.app.store.entry(widget.id)['body'] as Json;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Bill {0}', [b['number']]))),
      body: PageList(children: [
        Panel(padding: const EdgeInsets.all(20), children: [
          Row(children: [
            Expanded(
                child: Text(rupees(b['total'] as int),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, fontFeatures: figures))),
            Tag(b['payment'] == 'udhaar' ? tr('Udhaar') : tr('Naqd'), b['payment'] == 'udhaar' ? Tone.look : Tone.good),
          ]),
          const SizedBox(height: 6),
          Text('${dateTime(b['at'] as String)}  ${tr(b['author_name'] as String)}  ${b['customer']}',
              style: const TextStyle(color: C.soft)),
        ]),
        Panel(title: tr('Dawaiyan'), children: [for (final l in widget.app.store.billLines(widget.id)) _line(l)]),
      ]),
      bottomNavigationBar: back.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(onPressed: save, child: Text(tr('Wapsi save'))),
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
        subtitle: Text('${quantity(l, sold)}${returned > 0 ? tr('  ({0} wapas)', [quantity(l, returned)]) : ''}'
            '\n${rupees(l['amount'] as int)}'),
        trailing: left <= 0
            ? Text(tr('Poora wapas'))
            : OutlinedButton(
                onPressed: () async {
                  final q = await askQuantity(context, l, initial: back[id] ?? left, max: left, title: tr('Kitni wapas?'));
                  if (q != null) setState(() => back[id] = q);
                },
                child: Text(back[id] == null ? tr('Wapsi') : tr('Wapas: {0}', [quantity(l, back[id]!)])),
              ),
      ),
      if (back[id] != null)
        CheckboxListTile(
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(tr('Dawa kharab hai, bechne wale stock mein na daalein')),
          value: damaged.contains(id),
          onChanged: (v) => setState(() => v! ? damaged.add(id) : damaged.remove(id)),
        ),
    ]);
  }
}
