import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';

/// C. Checks given to distributors.
class ChequeScreen extends StatelessWidget {
  const ChequeScreen(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final list = app.store.cheques();
    return PageList(children: [
      Panel(padding: const EdgeInsets.all(20), children: [
        Text(tr('{0} check baqi', [list.length]), style: const TextStyle(color: C.soft)),
        Text(rupees(list.fold(0, (a, c) => a + (c['amount'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        const SizedBox(height: 14),
        Row(spacing: 12, children: [
          Expanded(child: FilledButton(onPressed: () => _add(context), child: Text(tr('Naya check')))),
          Expanded(child: OutlinedButton(onPressed: () => _holiday(context), child: Text(tr('Bank ki chutti')))),
        ]),
      ]),
      if (list.isEmpty) Empty(Icons.account_balance, tr('Koi check baqi nahi')),
      for (final c in list) _card(context, c),
      for (final h in app.store.holidays().entries) Text(tr('Chutti: {0}, {1}', [tr(h.value), h.key]), style: const TextStyle(color: C.soft)),
    ]);
  }

  Widget _card(BuildContext context, Json c) {
    final written = DateTime.parse(c['date'] as String), clear = c['clearing'] as DateTime;
    final bank = c['alert_bank'] as DateTime, moved = ymd(written) != ymd(clear);
    final now = app.store.clock();
    final days = DateTime.utc(clear.year, clear.month, clear.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
    return Panel(padding: const EdgeInsets.all(18), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c['payee'] as String, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text('${c['bank']} ${c['number']}', style: const TextStyle(color: C.soft)),
          ]),
        ),
        Text(rupees(c['amount'] as int),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, fontFeatures: figures)),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Tag(days < 0 ? tr('Tareekh guzar gayi') : days == 0 ? tr('Aaj clear hoga') : tr('{0} din baqi', [days]),
            days < 0 ? Tone.bad : days < 4 ? Tone.look : Tone.quiet),
        Tag(tr('Clearing {0} {1}', [dayName(clear), dayMonth(clear)]), Tone.good),
      ]),
      if (moved)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(tr('Check par {0} {1} hai. Bank band hoga, is liye agla kaam ka din.', [dayName(written), dayMonth(written)]),
              style: const TextStyle(color: C.haldiInk)),
        ),
      const SizedBox(height: 12),
      _alert(tr('{0} {1}, din 11 baje', [dayName(bank), dayMonth(bank)]), tr('Bank khula hai, paise dekh lein')),
      _alert(tr('{0} shuru hote hi, raat 12 baje', [dayMonth(clear)]), tr('Aaj {0} clear honge', [rupees(c['amount'] as int)])),
      const SizedBox(height: 10),
      Row(spacing: 12, children: [
        Expanded(
          child: OutlinedButton(
              onPressed: () => sendMessage(context,
                  to: tr('Check ki yaad-dihani'),
                  text: tr('*Check clear hone wala hai*\n\n{0}: {1}\n{2} {3}\n{4} {5}\n\nAccount mein paise dekh lein.', [c['payee'], rupees(c['amount'] as int), c['bank'], c['number'], dayName(clear), dayMonth(clear)])),
              child: Text(tr('Message'))),
        ),
        Expanded(
          child: FilledButton(
              onPressed: () async {
                if (await ask(context, tr('{0} ka {1} ka check clear ho gaya?', [c['payee'], rupees(c['amount'] as int)]))) {
                  app.store.record('cheque_done', {'ref': c['entry']});
                  app.changed();
                }
              },
              child: Text(tr('Clear ho gaya'))),
        ),
      ]),
    ]);
  }

  Widget _alert(String when, String what) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.notifications_active, size: 17, color: C.green),
          const SizedBox(width: 8),
          Expanded(
              child: Text.rich(TextSpan(children: [
            TextSpan(text: '$when. ', style: const TextStyle(fontWeight: FontWeight.w600)),
            TextSpan(text: what, style: const TextStyle(color: C.soft)),
          ]))),
        ]),
      );

  Future<void> _add(BuildContext context) async {
    final payee = TextEditingController(), number = TextEditingController(), amount = TextEditingController();
    DateTime? date;
    if (await showForm(context, tr('Naya check'), [
      TextField(controller: payee, autofocus: true, decoration: InputDecoration(labelText: tr('Kis ko diya'))),
      NumberField(amount, tr('Raqam (Rs)'), decimal: true),
      NumberField(number, tr('Check number')),
      DateField(tr('Check ki tareekh'), app.store.clock(), (d) => date = d),
    ], () {
      if (date == null) throw StoreError(tr('Check ki tareekh chunein'));
      app.store.saveCheque(
          bank: 'UBL', number: number.text, payee: payee.text, amount: parsePaisa(amount.text) ?? 0, date: date!);
    })) {
      app.changed();
    }
  }

  Future<void> _holiday(BuildContext context) async {
    final name = TextEditingController();
    DateTime? date;
    if (await showForm(context, tr('Bank ki chutti'), [
      TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('Kaunsi chutti (jaise Eid)'))),
      DateField(tr('Tareekh'), app.store.clock(), (d) => date = d),
    ], () {
      if (date == null || name.text.trim().isEmpty) throw StoreError(tr('Naam aur tareekh dono chahiye'));
      app.store.record('holiday', {'name': name.text.trim(), 'date': ymd(date!)});
    })) {
      app.changed();
    }
  }
}

class DateField extends StatefulWidget {
  const DateField(this.label, this.today, this.onPick, {super.key});
  final String label;
  final DateTime today;
  final void Function(DateTime) onPick;
  @override
  State<DateField> createState() => _DateFieldState();
}

class _DateFieldState extends State<DateField> {
  DateTime? date;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        icon: const Icon(Icons.calendar_today, size: 18),
        label: Text(date == null ? widget.label : '${dayName(date!)}${tr(', ')}${dayMonth(date!)} ${date!.year}'),
        onPressed: () async {
          final d = await showDatePicker(
              context: context,
              initialDate: date ?? widget.today,
              firstDate: DateTime(widget.today.year - 1),
              lastDate: DateTime(widget.today.year + 2));
          if (d == null) return;
          setState(() => date = d);
          widget.onPick(d);
        },
      );
}

/// B. What has run low, ready to send to each distributor.
class OrderScreen extends StatefulWidget {
  const OrderScreen(this.app, {super.key});
  final AppState app;
  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  /// Packs changed by hand, by medicine id. Zero leaves it out.
  final packs = <String, int>{};

  @override
  Widget build(BuildContext context) {
    final orders = widget.app.store.toOrder();
    if (orders.isEmpty) return Empty(Icons.task_alt, tr('Koi dawa kam nahi. Abhi order ki zaroorat nahi.'));
    int n(Json m) => packs[m['id']] ?? m['packs'] as int;
    return PageList(children: [
      for (final MapEntry(key: distributor, value: lines) in orders.entries)
        Panel(title: distributor, action: Tag(tr('{0} kam', [lines.length]), Tone.look), children: [
          for (final m in lines)
            ListTile(
              title: Text(m['name'] as String),
              subtitle: Text(tr('Bacha hai: {0}', [quantity(m, m['ok'] as int)])),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: tr('Kam karein'),
                    onPressed: n(m) == 0 ? null : () => setState(() => packs[m['id'] as String] = n(m) - 1),
                    icon: const Icon(Icons.remove_circle_outline)),
                SizedBox(width: 30, child: Text('${n(m)}', textAlign: TextAlign.center)),
                IconButton(
                    tooltip: tr('Zyada karein'),
                    onPressed: () => setState(() => packs[m['id'] as String] = n(m) + 1),
                    icon: const Icon(Icons.add_circle_outline)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: FilledButton.icon(
              icon: const Icon(Icons.send, size: 18),
              label: Text(tr('Order bhejein')),
              onPressed: lines.every((m) => n(m) == 0)
                  ? null
                  : () => sendMessage(context,
                      to: tr('{0} ka order', [distributor]),
                      text: widget.app.store.orderMessage(
                          distributor, [for (final m in lines) if (n(m) > 0) {...m, 'packs': n(m)}])),
            ),
          ),
        ]),
    ]);
  }
}

/// G. Batches near their end, by how near.
class ExpiryScreen extends StatelessWidget {
  const ExpiryScreen(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final all = app.store.expiring();
    final byDistributor = <String, List<Json>>{};
    for (final b in all) {
      if ((b['left'] as int) >= 0) byDistributor.putIfAbsent(b['distributor'] as String, () => []).add(b);
    }
    final groups = [
      (tr('Expire ho chuki'), Tone.bad, all.where((b) => (b['left'] as int) < 0)),
      (tr('1 mahine mein'), Tone.bad, all.where((b) => (b['left'] as int) >= 0 && (b['left'] as int) <= 1)),
      (tr('3 mahine mein'), Tone.look, all.where((b) => (b['left'] as int) > 1 && (b['left'] as int) <= 3)),
      (tr('6 mahine mein'), Tone.quiet, all.where((b) => (b['left'] as int) > 3)),
    ];
    return PageList(children: [
      Panel(padding: const EdgeInsets.all(20), children: [
        Text(tr('6 mahine mein expire hone wala maal'), style: TextStyle(color: C.soft)),
        Text(rupees(all.fold(0, (a, b) => a + (b['value'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        Text(tr('Khareed ki qeemat par'), style: TextStyle(color: C.soft, fontSize: 13.5)),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final MapEntry(key: d, value: list) in byDistributor.entries)
            FilledButton.icon(
                icon: const Icon(Icons.send, size: 18),
                label: Text(tr('{0} ko list', [d])),
                onPressed: () =>
                    sendMessage(context, to: tr('{0} ko expiry list', [d]), text: app.store.expiryMessage(d, list))),
        ]),
      ]),
      if (all.isEmpty) Empty(Icons.task_alt, tr('6 mahine tak koi dawa expire nahi')),
      for (final (title, tone, list) in groups)
        if (list.isNotEmpty)
          Panel(title: title, children: [
            for (final b in list)
              ListTile(
                leading: IconBox(unitIcon(b['unit']), tone: tone),
                title: Text(b['name'] as String),
                subtitle: Text(tr('{0}, batch {1}\n{2}', [b['distributor'], b['batch_no'], quantity(b, b['ok'] as int)])),
                trailing: Tag(b['expiry'] as String, tone),
              ),
          ]),
    ]);
  }
}

/// E. The day in one message.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen(this.app, {super.key});
  final AppState app;
  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  int back = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.app.store, t = store.dayStart();
    final day = DateTime(t.year, t.month, t.day - back, 2);
    final s = store.daySummary(day);
    return PageList(children: [
      SegmentedButton(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(value: 0, label: Text(tr('Aaj'))),
          ButtonSegment(value: 1, label: Text(tr('Kal'))),
          ButtonSegment(value: 2, label: Text(tr('Parson'))),
        ],
        selected: {back},
        onSelectionChanged: (v) => setState(() => back = v.first),
      ),
      const SizedBox(height: 16),
      Panel(padding: const EdgeInsets.all(20), children: [
        Text('${dayName(day)}${tr(', ')}${dayMonth(day)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(tr('Raat 2 baje se agli raat 2 baje tak'), style: TextStyle(color: C.soft, fontSize: 13.5)),
        const SizedBox(height: 12),
        AmountRow(tr('Sale ({0} bill)', [s['bills']]), rupees(s['sale'] as int)),
        AmountRow(tr('Naqd'), rupees(s['naqd'] as int)),
        AmountRow(tr('Udhaar'), rupees(s['udhaar'] as int)),
        AmountRow(tr('Udhaar wapas mila'), rupees(s['received'] as int)),
        const Divider(height: 18),
        AmountRow(tr('Munafa'), rupees(s['profit'] as int)),
        AmountRow(tr('Dukaan ka kharcha'), rupees(-(s['kharcha'] as int))),
        const Divider(height: 18),
        AmountRow(tr('Bachat'), rupees(s['bachat'] as int),
            bold: true, color: (s['bachat'] as int) < 0 ? C.red : C.green),
        const SizedBox(height: 16),
        FilledButton.icon(
            icon: const Icon(Icons.send, size: 18),
            label: Text(tr('Summary bhejein')),
            onPressed: () => sendMessage(context, to: tr('Raat ki summary'), text: store.summaryMessage(day))),
      ]),
    ]);
  }
}
