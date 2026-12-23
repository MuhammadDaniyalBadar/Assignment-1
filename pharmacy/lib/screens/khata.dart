import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';
import 'bills.dart';

/// D. Each customer's udhaar.
class UdhaarScreen extends StatelessWidget {
  const UdhaarScreen(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final all = app.store.customers();
    final owing = all.where((c) => (c['balance'] as int) > 0).toList();
    return PageList(children: [
      Panel(padding: const EdgeInsets.all(20), children: [
        const Text('Logon se lena hai', style: TextStyle(color: C.soft)),
        Text(rupees(owing.fold(0, (a, c) => a + (c['balance'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        const SizedBox(height: 14),
        FilledButton.icon(
            onPressed: owing.isEmpty ? null : () => push(context, MonthMessages(app)),
            icon: const Icon(Icons.send, size: 18),
            label: Text('Mahine ke message (${owing.length})')),
      ]),
      Panel(
        title: 'Customers',
        action: TextButton.icon(
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: const Text('Naya'),
          onPressed: () async {
            final name = TextEditingController(), phone = TextEditingController();
            if (await showForm(context, 'Naya customer', [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Naam')),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'WhatsApp number')),
            ], () => app.store.saveCustomer(name.text, phone.text))) {
              app.changed();
            }
          },
        ),
        children: [
          if (all.isEmpty) const Empty(Icons.menu_book, 'Abhi koi customer nahi'),
          for (final c in all)
            ListTile(
              leading: CircleAvatar(
                  backgroundColor: C.mint,
                  foregroundColor: C.deep,
                  child: Text((c['name'] as String)[0], style: const TextStyle(fontWeight: FontWeight.w700))),
              title: Text(c['name'] as String),
              subtitle: Text(c['last'] == '' ? 'Abhi koi udhaar nahi' : 'Aakhri: ${dateTime(c['last'] as String)}'),
              trailing: Text(rupees(c['balance'] as int)),
              onTap: () => push(context, CustomerScreen(app, c['name'] as String)),
            ),
        ],
      ),
    ]);
  }
}

class CustomerScreen extends StatelessWidget {
  const CustomerScreen(this.app, this.name, {super.key});
  final AppState app;
  final String name;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final c = app.store.customers().firstWhere((c) => c['name'] == name);
          final rows = app.store.ledger(name).reversed.toList();
          return Scaffold(
            appBar: AppBar(title: Text(name)),
            body: PageList(children: [
              Panel(padding: const EdgeInsets.all(20), children: [
                const Text('Baqaya', style: TextStyle(color: C.soft)),
                Text(rupees(c['balance'] as int),
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, fontFeatures: figures)),
                const SizedBox(height: 14),
                Row(spacing: 12, children: [
                  Expanded(
                    child: FilledButton(
                        onPressed: () async {
                          final amount = TextEditingController();
                          if (await showForm(context, 'Raqam mili', [
                            NumberField(amount, 'Kitne diye (Rs)', decimal: true, autofocus: true),
                          ], () => app.store.takePayment(name, parsePaisa(amount.text) ?? 0))) {
                            app.changed();
                          }
                        },
                        child: const Text('Raqam mili')),
                  ),
                  Expanded(
                    child: OutlinedButton(
                        onPressed: () => sendMessage(context,
                            to: name, phone: c['phone'] as String, text: app.store.monthMessage(c)),
                        child: const Text('Message')),
                  ),
                ]),
              ]),
              Panel(title: 'Khata', children: [
                if (rows.isEmpty) const Empty(Icons.menu_book, 'Abhi koi udhaar nahi'),
                for (final r in rows)
                  ListTile(
                    leading: IconBox(
                        switch (r['kind']) {
                          'sale' => Icons.receipt_long,
                          'return' => Icons.undo,
                          _ => Icons.payments,
                        },
                        tone: r['kind'] == 'sale' ? Tone.look : Tone.good),
                    title: Text(switch (r['kind']) {
                      'sale' => 'Bill ${r['number']}',
                      'return' => 'Wapsi ${r['number']}',
                      _ => 'Raqam mili',
                    }),
                    subtitle: Text(dateTime(r['at'] as String)),
                    trailing: Trail([
                          Text(rupees(r['amount'] as int),
                              style: TextStyle(color: (r['amount'] as int) < 0 ? C.green : C.ink)),
                          Text('baqaya ${rupees(r['balance'] as int)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: C.soft)),
                        ]),
                    onTap: r['kind'] == 'sale' ? () => push(context, BillDetail(app, r['id'] as String)) : null,
                  ),
              ]),
            ]),
          );
        },
      );
}

/// The 1st of the month: every customer's message, one tap each.
class MonthMessages extends StatefulWidget {
  const MonthMessages(this.app, {super.key});
  final AppState app;
  @override
  State<MonthMessages> createState() => _MonthMessagesState();
}

class _MonthMessagesState extends State<MonthMessages> {
  final opened = <String>{};

  @override
  Widget build(BuildContext context) {
    final store = widget.app.store;
    final owing = store.customers().where((c) => (c['balance'] as int) > 0).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Mahine ke message')),
      body: PageList(children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text('${opened.length} / ${owing.length} WhatsApp mein khul gaye. Har mahine ki 1 tareekh ko ye list tayyar hogi.',
              style: const TextStyle(color: C.soft)),
        ),
        Panel(children: [
          for (final c in owing)
            ListTile(
              leading: IconBox(opened.contains(c['name']) ? Icons.done_all : Icons.schedule_send,
                  tone: opened.contains(c['name']) ? Tone.good : Tone.look),
              title: Text(c['name'] as String),
              subtitle: Text('Baqaya ${rupees(c['balance'] as int)}'),
              trailing: const Icon(Icons.chevron_right, color: C.soft),
              onTap: () async {
                if (await sendMessage(context,
                        to: c['name'] as String, phone: c['phone'] as String, text: store.monthMessage(c)) &&
                    mounted) {
                  setState(() => opened.add(c['name'] as String));
                }
              },
            ),
        ]),
      ]),
    );
  }
}

/// F. Ghar, dukaan and larke, each apart.
class KharchaScreen extends StatefulWidget {
  const KharchaScreen(this.app, {super.key});
  final AppState app;
  @override
  State<KharchaScreen> createState() => _KharchaScreenState();
}

class _KharchaScreenState extends State<KharchaScreen> {
  String tab = 'ghar';
  Store get store => widget.app.store;

  Future<void> add([String staff = '']) async {
    final amount = TextEditingController(), note = TextEditingController();
    final advance = staff != '';
    if (await showForm(context, advance ? '$staff ne liye' : tab == 'ghar' ? 'Ghar ka kharcha' : 'Dukaan ka kharcha', [
      NumberField(amount, 'Raqam (Rs)', decimal: true, autofocus: true),
      TextField(
          controller: note, decoration: InputDecoration(labelText: advance ? 'Wajah (agar ho)' : 'Kis cheez ka kharcha')),
    ], () => store.spend(advance ? 'advance' : tab, parsePaisa(amount.text) ?? 0, note.text, staff: staff))) {
      widget.app.changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = store.month();
    return PageList(children: [
      SegmentedButton(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'ghar', label: Text('Ghar')),
          ButtonSegment(value: 'larke', label: Text('Larke')),
          ButtonSegment(value: 'dukaan', label: Text('Dukaan')),
        ],
        selected: {tab},
        onSelectionChanged: (s) => setState(() => tab = s.first),
      ),
      const SizedBox(height: 16),
      if (tab == 'larke') ..._larke() else ..._list(from, to),
    ]);
  }

  List<Widget> _list(DateTime from, DateTime to) => [
        Panel(padding: const EdgeInsets.all(20), children: [
          Text('${monthName(from)}, ${tab == 'ghar' ? 'ghar' : 'dukaan'} ka kharcha', style: const TextStyle(color: C.soft)),
          Text(rupees(store.spent(from, to, tab)),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
          const SizedBox(height: 4),
          Text(tab == 'ghar' ? 'Dukaan ke munafe se nahi kaatta' : 'Munafe se kaat kar bachat banti hai',
              style: const TextStyle(color: C.soft, fontSize: 13.5)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: add, icon: const Icon(Icons.add), label: const Text('Kharcha likhein')),
        ]),
        Panel(children: [
          if (store.expenses(from, to, tab).isEmpty) const Empty(Icons.payments, 'Is mahine koi kharcha nahi'),
          for (final e in store.expenses(from, to, tab))
            ListTile(
              leading: IconBox(tab == 'ghar' ? Icons.home : Icons.storefront, tone: Tone.quiet),
              title: Text(e['note'] as String),
              subtitle: Text(dateTime(e['at'] as String)),
              trailing: Text(rupees(e['amount'] as int)),
            ),
        ]),
      ];

  List<Widget> _larke() => [
        for (final a in store.staffAccounts())
          Panel(padding: const EdgeInsets.all(18), children: [
            Row(children: [
              Expanded(
                  child: Text(a['name'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              if (a['paid'] == true) const Tag('Salary de di', Tone.good),
            ]),
            const SizedBox(height: 8),
            AmountRow('Salary', rupees(a['salary'] as int)),
            AmountRow('Is mahine liye', '- ${rupees(a['advance'] as int)}'),
            const Divider(),
            AmountRow('Dene hain', rupees(a['paid'] == true ? 0 : a['left'] as int), bold: true, color: C.green),
            const SizedBox(height: 10),
            Row(spacing: 12, children: [
              Expanded(child: OutlinedButton(onPressed: () => add(a['name'] as String), child: const Text('Advance'))),
              Expanded(
                child: FilledButton(
                    onPressed: a['paid'] == true || (a['left'] as int) <= 0
                        ? null
                        : () async {
                            if (await ask(context, '${a['name']} ko ${rupees(a['left'] as int)} de diye?')) {
                              store.spend('salary', a['left'] as int, '', staff: a['name'] as String);
                              widget.app.changed();
                            }
                          },
                    child: const Text('Salary de di')),
              ),
            ]),
          ]),
        OutlinedButton.icon(
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: const Text('Naya larka ya salary badlein'),
          onPressed: () async {
            final name = TextEditingController(), pay = TextEditingController();
            if (await showForm(context, 'Larke ki salary', [
              TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Naam')),
              NumberField(pay, 'Mahine ki salary (Rs)', decimal: true),
            ], () {
              final p = parsePaisa(pay.text) ?? 0;
              if (name.text.trim().isEmpty || p < 1) throw StoreError('Naam aur salary likhein');
              store.record('staff', {'name': name.text.trim(), 'salary': p});
            })) {
              widget.app.changed();
            }
          },
        ),
      ];
}
