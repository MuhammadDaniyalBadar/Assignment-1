import 'package:flutter/material.dart';

import '../app_state.dart';
import '../demo.dart';
import '../khata.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';

/// A. From a photo of the distributor's bill to stock.
/// Demo: the reading is prepared beforehand; the tax, the check of the total and the stock are the real thing.
class ScanScreen extends StatefulWidget {
  const ScanScreen(this.app, {super.key});
  final AppState app;
  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  SampleBill? bill;
  bool reading = false, addHalf = true, sure = false;

  Future<void> read(SampleBill b) async {
    setState(() {
      bill = b;
      reading = true;
      addHalf = true;
      sure = b.unsure < 0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => reading = false);
  }

  int get tax => bill!.tax == BillTax.none && addHalf ? halfPercent(bill!.sum) : bill!.taxAmount;
  List<int> get costs => spreadTax([for (final l in bill!.lines) l.$3], tax);

  Future<void> save() async {
    final b = bill!, store = widget.app.store, cost = costs;
    final ids = {for (final m in store.medicines()) m['name']: m};
    final now = store.clock();
    final ok = await guard(context, (c) => store.receive('purchase', [
          for (final (i, l) in b.lines.indexed)
            ReceiveLine(
                medicineId: ids[l.$1]!['id'] as String, qty: l.$2 * (ids[l.$1]!['pack_size'] as int),
                expiry: _expiry(now, i), cost: cost[i], batchNo: l.$4)
        ], distributor: b.distributor, billNo: b.number, billTotal: b.sum + tax, confirmed: c));
    if (!ok) return;
    widget.app.changed();
    setState(() => bill = null);
    if (mounted) toast(context, tr('{0} dawaiyan stock mein aa gayin', [b.lines.length]));
  }

  static String _expiry(DateTime now, int i) => ymd(DateTime(now.year + 2, now.month + i)).substring(0, 7);

  @override
  Widget build(BuildContext context) {
    final b = bill;
    if (b == null) return _pick();
    final paper = _Paper(b, reading: reading);
    if (reading) {
      return PageList(width: 460, children: [
        paper,
        const SizedBox(height: 20),
        Text(tr('Bill parha ja raha hai...'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
      ]);
    }
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth < 860
          ? PageList(children: [_review(), paper])
          : PageList(width: 1080, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 20, children: [
                Expanded(flex: 2, child: paper),
                Expanded(flex: 3, child: _review()),
              ]),
            ]),
    );
  }

  Widget _pick() => PageList(children: [
        Panel(padding: const EdgeInsets.all(20), children: [
          Text(tr('Bill ki tasveer lein, baqi app karegi'),
              style: TextStyle(fontSize: 20, height: 1.3, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
              tr('Dawa, tadaad, batch, expiry aur 0.5% tax khud bhar jayega. Aap dekh kar "Theek hai" dabayenge, tab hi stock barhega.'),
              style: TextStyle(color: C.soft, height: 1.45)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.haldiBg, borderRadius: BorderRadius.circular(12)),
            child: Text(tr('Namoona app mein camera aur AI nahi lagi. Neeche se ek namoona bill chun kar dekhein.'),
                style: TextStyle(color: C.haldiInk)),
          ),
        ]),
        Panel(title: tr('Namoona bill'), children: [
          for (final b in sampleBills)
            ListTile(
              leading: const IconBox(Icons.document_scanner),
              title: Text(tr(b.distributor)),
              subtitle: Text(tr('{0}\n{1} dawaiyan', [tr(b.about), b.lines.length])),
              trailing: Text(rupees(b.total)),
              onTap: () => read(b),
            ),
        ]),
      ]);

  Widget _review() {
    final b = bill!, cost = costs;
    final meds = {for (final m in widget.app.store.medicines()) m['name']: m};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Panel(
        title: tr('{0}, bill {1}', [tr(b.distributor), b.number]),
        action: TextButton(onPressed: () => setState(() => bill = null), child: Text(tr('Doosra bill'))),
        children: [
          for (final (i, l) in b.lines.indexed)
            ListTile(
              title: Text(l.$1),
              subtitle: Text(tr('{0} {1}, batch {2}, expiry {3}', [l.$2, unitName(meds[l.$1]!['pack_size'] == 1 ? meds[l.$1]!['unit'] : 'dabba', l.$2), l.$4, _expiry(widget.app.store.clock(), i)])),
              trailing: Trail([
                    Text(rupees(cost[i])),
                    if (cost[i] != l.$3)
                      Text(tr('tax {0}', [rupees(cost[i] - l.$3)]),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: C.soft)),
                  ]),
            ),
          if (b.unsure >= 0)
            CheckboxListTile(
              tileColor: C.haldiBg,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(tr('{0} saaf nahi parha gaya', [b.lines[b.unsure].$1])),
              subtitle: Text(tr('Bill se milayein: {0} dabba, batch {1}', [b.lines[b.unsure].$2, b.lines[b.unsure].$4])),
              value: sure,
              onChanged: (v) => setState(() => sure = v!),
            ),
        ],
      ),
      Panel(padding: const EdgeInsets.all(18), children: [
        Text(
            switch (b.tax) {
              BillTax.included => tr('Tax har line mein pehle se shamil hai. App kuch nahi jorti.'),
              BillTax.below => tr('Tax neeche alag likha tha. App ne har dawa par us ki raqam ke hisaab se baant diya.'),
              BillTax.none => tr('Is bill par tax nahi likha.'),
            },
            style: const TextStyle(color: C.soft, height: 1.4)),
        if (b.tax == BillTax.none)
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Har dawa par 0.5% tax lagayein')),
              value: addHalf,
              onChanged: (v) => setState(() => addHalf = v)),
        const SizedBox(height: 8),
        AmountRow(tr('Dawaiyon ki raqam'), rupees(b.sum)),
        AmountRow(tr('Tax'), b.tax == BillTax.included ? tr('shamil hai') : rupees(tax)),
        AmountRow(tr('Kul khareed'), rupees(b.sum + tax), bold: true),
        const SizedBox(height: 10),
        Align(alignment: AlignmentDirectional.centerStart, child: Tag(tr('Lines ka jor bill ke barabar hai'), Tone.good)),
        const SizedBox(height: 16),
        FilledButton(onPressed: sure ? save : null, child: Text(tr('Theek hai, stock mein daalein'))),
      ]),
    ]);
  }
}

/// The bill as the photo shows it.
class _Paper extends StatelessWidget {
  const _Paper(this.b, {required this.reading});
  final SampleBill b;
  final bool reading;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 12.5, fontFeatures: figures, color: Color(0xFF3A3A34));
    Widget row(String a, String q, String r, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: DefaultTextStyle(
            style: small.copyWith(fontWeight: bold ? FontWeight.w700 : null),
            child: Row(children: [
              Expanded(child: Text(a)),
              SizedBox(width: 38, child: Text(q, textAlign: TextAlign.right)),
              SizedBox(width: 92, child: Text(r, textAlign: TextAlign.right)),
            ]),
          ),
        );
    // The distributor's paper is in English, whatever the app's language.
    final paper = Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      decoration: const BoxDecoration(
          color: Color(0xFFFFFCF0), boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 4))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(b.distributor.toUpperCase(),
            textAlign: TextAlign.center, style: small.copyWith(fontSize: 19, fontWeight: FontWeight.w700)),
        Text('SAMPLE, bill no. ${b.number}', textAlign: TextAlign.center, style: small),
        const Divider(height: 22, color: Color(0xFF77756A)),
        row('Item', 'Qty', 'Amount', bold: true),
        for (final l in b.lines) row('${l.$1}\n${l.$4}', '${l.$2}', rupees(l.$3)),
        const Divider(height: 22, color: Color(0xFF77756A)),
        if (b.tax == BillTax.below) row('Advance tax 0.5%', '', rupees(b.taxAmount)),
        row('TOTAL', '', rupees(b.total), bold: true),
      ]),
      ),
    );
    if (!reading || MediaQuery.disableAnimationsOf(context)) return paper;
    return ClipRect(
      child: Stack(children: [
        paper,
        Positioned.fill(
          child: TweenAnimationBuilder(
            tween: Tween(begin: -1.0, end: 1.0),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeInOut,
            builder: (_, y, _) => Align(
              alignment: Alignment(0, y),
              child: Container(height: 44, color: C.green.withValues(alpha: .22)),
            ),
          ),
        ),
      ]),
    );
  }
}
