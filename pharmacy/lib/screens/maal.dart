import 'dart:convert';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../lang.dart';
import '../store.dart';
import '../ui.dart';
import 'stock.dart';

/// Typing in a distributor bill or the opening stock. Kept on disk until saved.
class MaalScreen extends StatefulWidget {
  const MaalScreen(this.app, {super.key});
  final AppState app;
  @override
  State<MaalScreen> createState() => _MaalScreenState();
}

class _MaalScreenState extends State<MaalScreen> {
  String kind = 'purchase';
  List<Json> lines = [];
  final distributor = TextEditingController(), billNo = TextEditingController(), total = TextEditingController();
  Store get store => widget.app.store;

  @override
  void initState() {
    super.initState();
    final d = store.meta('draft_maal');
    if (d == null) return;
    final j = jsonDecode(d) as Json;
    kind = j['kind'] as String;
    lines = List<Json>.from(j['lines'] as List);
    distributor.text = j['distributor'] as String;
    billNo.text = j['bill_no'] as String;
    total.text = j['total'] as String;
  }

  @override
  void dispose() {
    distributor.dispose();
    billNo.dispose();
    total.dispose();
    super.dispose();
  }

  void change(VoidCallback f) {
    setState(f);
    store.setMeta('draft_maal', jsonEncode({
      'kind': kind, 'lines': lines, 'distributor': distributor.text, 'bill_no': billNo.text, 'total': total.text,
    }));
  }

  Future<void> addLine() async {
    final m = await push<Json>(
        context,
        Scaffold(
          appBar: AppBar(title: Text(tr('Dawa chunein')), actions: [
            Builder(
                builder: (c) => TextButton(
                    onPressed: () async {
                      final id = await editMedicine(c, widget.app);
                      if (id != null && c.mounted) Navigator.pop(c, store.medicine(id));
                    },
                    child: Text(tr('Nayi dawa')))),
          ]),
          body: Builder(
              builder: (c) => MedicineList(
                  autofocus: true,
                  items: store.medicines(),
                  tile: (m) => ListTile(
                      title: Text(m['name'] as String),
                      subtitle: Text(m['company'] as String),
                      onTap: () => Navigator.pop(c, m)))),
        ));
    if (m == null || !mounted) return;
    final line = await showDialog<Json>(context: context, builder: (_) => _LineDialog(m));
    if (line != null) change(() => lines.add(line));
  }

  Future<void> save() async {
    final ok = await guard(
        context,
        (c) => store.receive(
              kind,
              [
                for (final l in lines)
                  ReceiveLine(
                      medicineId: l['id'] as String,
                      qty: l['qty'] as int,
                      expiry: l['expiry'] as String,
                      cost: l['cost'] as int,
                      batchNo: l['batch_no'] as String)
              ],
              distributor: distributor.text.trim(),
              billNo: billNo.text.trim(),
              billTotal: parsePaisa(total.text),
              confirmed: c,
            ));
    if (!ok) return;
    setState(() {
      lines = [];
      distributor.clear();
      billNo.clear();
      total.clear();
    });
    store.setMeta('draft_maal', null);
    widget.app.changed();
    if (mounted) toast(context, tr('Maal stock mein aa gaya'));
  }

  @override
  Widget build(BuildContext context) {
    final sum = lines.fold(0, (a, l) => a + (l['cost'] as int));
    final purchase = kind == 'purchase';
    return PageList(children: [
      SegmentedButton(
        segments: [
          ButtonSegment(value: 'purchase', label: Text(tr('Distributor bill'))),
          ButtonSegment(value: 'opening', label: Text(tr('Shuru ki ginti'))),
        ],
        selected: {kind},
        onSelectionChanged: (s) => change(() => kind = s.first),
      ),
      const SizedBox(height: 12),
      Row(spacing: 12, children: [
        Expanded(
            child: TextField(
                controller: distributor,
                decoration: InputDecoration(labelText: tr('Distributor')),
                onChanged: (_) => change(() {}))),
        if (purchase)
          Expanded(
              child: TextField(
                  controller: billNo,
                  decoration: InputDecoration(labelText: tr('Bill number')),
                  onChanged: (_) => change(() {}))),
      ]),
      const SizedBox(height: 8),
      for (final (i, l) in lines.indexed)
        Builder(builder: (_) {
          final m = store.medicine(l['id'] as String);
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(m['name'] as String),
            subtitle: Text(tr('{0}  expiry {1}  {2}', [quantity(m, l['qty'] as int), l['expiry'], l['batch_no']])),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(rupees(l['cost'] as int)),
              IconButton(
                  tooltip: tr('Hatayein'),
                  icon: const Icon(Icons.close),
                  onPressed: () => change(() => lines.removeAt(i))),
            ]),
          );
        }),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: OutlinedButton.icon(
            onPressed: addLine, icon: const Icon(Icons.add), label: Text(tr('Dawa daalein'))),
      ),
      const SizedBox(height: 16),
      if (purchase)
        NumberField(total, tr('Bill par likhi kul raqam (Rs)'), decimal: true, onChanged: (_) => change(() {})),
      const SizedBox(height: 12),
      Text(tr('Lines ka jor: {0}', [rupees(sum)]), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      FilledButton(onPressed: lines.isEmpty ? null : save, child: Text(tr('Theek hai, stock mein daalein'))),
    ]);
  }
}

class _LineDialog extends StatefulWidget {
  const _LineDialog(this.m);
  final Json m;
  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  final packs = TextEditingController(), loose = TextEditingController(), cost = TextEditingController();
  final month = TextEditingController(), year = TextEditingController(), batch = TextEditingController();
  String? error;

  @override
  void dispose() {
    for (final c in [packs, loose, cost, month, year, batch]) {
      c.dispose();
    }
    super.dispose();
  }

  void done() {
    final pack = widget.m['pack_size'] as int;
    final qty = (int.tryParse(packs.text) ?? 0) * pack + (int.tryParse(loose.text) ?? 0);
    final mm = int.tryParse(month.text) ?? 0;
    var yy = int.tryParse(year.text) ?? 0;
    if (yy < 100) yy += 2000;
    final paisa = parsePaisa(cost.text);
    final e = qty < 1
        ? tr('Tadaad likhein')
        : mm < 1 || mm > 12 || yy < 2020 || yy > 2099
            ? tr('Expiry ka mahina aur saal likhein')
            : paisa == null
                ? tr('Khareed ki raqam likhein')
                : null;
    if (e != null) return setState(() => error = e);
    Navigator.pop(context, <String, dynamic>{
      'id': widget.m['id'], 'qty': qty, 'cost': paisa, 'batch_no': batch.text.trim(),
      'expiry': '$yy-${'$mm'.padLeft(2, '0')}',
    });
  }

  @override
  Widget build(BuildContext context) {
    final pack = widget.m['pack_size'] as int;
    return AlertDialog(
      title: Text(widget.m['name'] as String),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
          if (pack > 1) Text(tr('1 dabba = {0} {1}', [pack, unitName(widget.m['unit'], pack)])),
          const SizedBox(height: 2),
          Row(spacing: 12, children: [
            if (pack > 1) Expanded(child: NumberField(packs, tr('Dabba'), autofocus: true)),
            Expanded(child: NumberField(loose, unitName(widget.m['unit'], 2), autofocus: pack == 1)),
          ]),
          Row(spacing: 12, children: [
            Expanded(child: NumberField(month, tr('Expiry mahina'))),
            Expanded(child: NumberField(year, tr('Expiry saal'))),
          ]),
          TextField(controller: batch, decoration: InputDecoration(labelText: tr('Batch number (agar ho)'))),
          NumberField(cost, tr('Is line ki kul khareed, tax samet (Rs)'), decimal: true),
          if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Rehne dein'))),
        FilledButton(onPressed: done, child: Text(tr('Daalein'))),
      ],
    );
  }
}
