import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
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
        Text('${list.length} check baqi', style: const TextStyle(color: C.soft)),
        Text(rupees(list.fold(0, (a, c) => a + (c['amount'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        const SizedBox(height: 14),
        Row(spacing: 12, children: [
          Expanded(child: FilledButton(onPressed: () => _add(context), child: const Text('Naya check'))),
          Expanded(child: OutlinedButton(onPressed: () => _holiday(context), child: const Text('Bank ki chutti'))),
        ]),
      ]),
      if (list.isEmpty) const Empty(Icons.account_balance, 'Koi check baqi nahi'),
      for (final c in list) _card(context, c),
      for (final h in app.store.holidays().entries) Text('Chutti: ${h.value}, ${h.key}', style: const TextStyle(color: C.soft)),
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
        Tag(days < 0 ? 'Tareekh guzar gayi' : days == 0 ? 'Aaj clear hoga' : '$days din baqi',
            days < 0 ? Tone.bad : days < 4 ? Tone.look : Tone.quiet),
        Tag('Clearing ${dayName(clear)} ${dayMonth(clear)}', Tone.good),
      ]),
      if (moved)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('Check par ${dayName(written)} ${dayMonth(written)} hai. Bank band hoga, is liye agla kaam ka din.',
              style: const TextStyle(color: C.haldiInk)),
        ),
      const SizedBox(height: 12),
      _alert('${dayName(bank)} ${dayMonth(bank)}, din 11 baje', 'Bank khula hai, paise dekh lein'),
      _alert('${dayMonth(clear)} shuru hote hi, raat 12 baje', 'Aaj ${rupees(c['amount'] as int)} clear honge'),
      const SizedBox(height: 10),
      Row(spacing: 12, children: [
        Expanded(
          child: OutlinedButton(
              onPressed: () => sendMessage(context,
                  to: 'Check ki yaad-dihani',
                  text: '*Check clear hone wala hai*\n\n${c['payee']}: ${rupees(c['amount'] as int)}\n'
                      '${c['bank']} ${c['number']}\n${dayName(clear)} ${dayMonth(clear)}\n\nAccount mein paise dekh lein.'),
              child: const Text('Message')),
        ),
        Expanded(
          child: FilledButton(
              onPressed: () async {
                if (await ask(context, '${c['payee']} ka ${rupees(c['amount'] as int)} ka check clear ho gaya?')) {
                  app.store.record('cheque_done', {'ref': c['entry']});
                  app.changed();
                }
              },
              child: const Text('Clear ho gaya')),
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
    if (await showForm(context, 'Naya check', [
      TextField(controller: payee, autofocus: true, decoration: const InputDecoration(labelText: 'Kis ko diya')),
      NumberField(amount, 'Raqam (Rs)', decimal: true),
      NumberField(number, 'Check number'),
      DateField('Check ki tareekh', app.store.clock(), (d) => date = d),
    ], () {
      if (date == null) throw StoreError('Check ki tareekh chunein');
      app.store.saveCheque(
          bank: 'UBL', number: number.text, payee: payee.text, amount: parsePaisa(amount.text) ?? 0, date: date!);
    })) {
      app.changed();
    }
  }

  Future<void> _holiday(BuildContext context) async {
    final name = TextEditingController();
    DateTime? date;
    if (await showForm(context, 'Bank ki chutti', [
      TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Kaunsi chutti (jaise Eid)')),
      DateField('Tareekh', app.store.clock(), (d) => date = d),
    ], () {
      if (date == null || name.text.trim().isEmpty) throw StoreError('Naam aur tareekh dono chahiye');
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
        label: Text(date == null ? widget.label : '${dayName(date!)}, ${dayMonth(date!)} ${date!.year}'),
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
    if (orders.isEmpty) return const Empty(Icons.task_alt, 'Koi dawa kam nahi. Abhi order ki zaroorat nahi.');
    int n(Json m) => packs[m['id']] ?? m['packs'] as int;
    return PageList(children: [
      for (final MapEntry(key: distributor, value: lines) in orders.entries)
        Panel(title: distributor, action: Tag('${lines.length} kam', Tone.look), children: [
          for (final m in lines)
            ListTile(
              title: Text(m['name'] as String),
              subtitle: Text('Bacha hai: ${quantity(m, m['ok'] as int)}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: 'Kam',
                    onPressed: n(m) == 0 ? null : () => setState(() => packs[m['id'] as String] = n(m) - 1),
                    icon: const Icon(Icons.remove_circle_outline)),
                SizedBox(width: 30, child: Text('${n(m)}', textAlign: TextAlign.center)),
                IconButton(
                    tooltip: 'Zyada',
                    onPressed: () => setState(() => packs[m['id'] as String] = n(m) + 1),
                    icon: const Icon(Icons.add_circle_outline)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: FilledButton.icon(
              icon: const Icon(Icons.send, size: 18),
              label: const Text('Order bhejein'),
              onPressed: lines.every((m) => n(m) == 0)
                  ? null
                  : () => sendMessage(context,
                      to: '$distributor ka order',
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
      ('Expire ho chuki', Tone.bad, all.where((b) => (b['left'] as int) < 0)),
      ('1 mahine mein', Tone.bad, all.where((b) => (b['left'] as int) >= 0 && (b['left'] as int) <= 1)),
      ('3 mahine mein', Tone.look, all.where((b) => (b['left'] as int) > 1 && (b['left'] as int) <= 3)),
      ('6 mahine mein', Tone.quiet, all.where((b) => (b['left'] as int) > 3)),
    ];
    return PageList(children: [
      Panel(padding: const EdgeInsets.all(20), children: [
        const Text('6 mahine mein expire hone wala maal', style: TextStyle(color: C.soft)),
        Text(rupees(all.fold(0, (a, b) => a + (b['value'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        const Text('Khareed ki qeemat par', style: TextStyle(color: C.soft, fontSize: 13.5)),
        const SizedBox(height: 14),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final MapEntry(key: d, value: list) in byDistributor.entries)
            FilledButton.icon(
                icon: const Icon(Icons.send, size: 18),
                label: Text('$d ko list'),
                onPressed: () =>
                    sendMessage(context, to: '$d ko expiry list', text: app.store.expiryMessage(d, list))),
        ]),
      ]),
      if (all.isEmpty) const Empty(Icons.task_alt, '6 mahine tak koi dawa expire nahi'),
      for (final (title, tone, list) in groups)
        if (list.isNotEmpty)
          Panel(title: title, children: [
            for (final b in list)
              ListTile(
                leading: IconBox(unitIcon(b['unit']), tone: tone),
                title: Text(b['name'] as String),
                subtitle: Text('${b['distributor']}, batch ${b['batch_no']}\n${quantity(b, b['ok'] as int)}'),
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
        segments: const [
          ButtonSegment(value: 0, label: Text('Aaj')),
          ButtonSegment(value: 1, label: Text('Kal')),
          ButtonSegment(value: 2, label: Text('Parson')),
        ],
        selected: {back},
        onSelectionChanged: (v) => setState(() => back = v.first),
      ),
      const SizedBox(height: 16),
      Panel(padding: const EdgeInsets.all(20), children: [
        Text('${dayName(day)}, ${dayMonth(day)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const Text('Raat 2 baje se agli raat 2 baje tak', style: TextStyle(color: C.soft, fontSize: 13.5)),
        const SizedBox(height: 12),
        AmountRow('Sale (${s['bills']} bill)', rupees(s['sale'] as int)),
        AmountRow('Naqd', rupees(s['naqd'] as int)),
        AmountRow('Udhaar', rupees(s['udhaar'] as int)),
        AmountRow('Udhaar wapas mila', rupees(s['received'] as int)),
        const Divider(height: 18),
        AmountRow('Munafa', rupees(s['profit'] as int)),
        AmountRow('Dukaan ka kharcha', '- ${rupees(s['kharcha'] as int)}'),
        const Divider(height: 18),
        AmountRow('Bachat', rupees(s['bachat'] as int),
            bold: true, color: (s['bachat'] as int) < 0 ? C.red : C.green),
        const SizedBox(height: 16),
        FilledButton.icon(
            icon: const Icon(Icons.send, size: 18),
            label: const Text('Summary bhejein'),
            onPressed: () => sendMessage(context, to: 'Raat ki summary', text: store.summaryMessage(day))),
      ]),
    ]);
  }
}
