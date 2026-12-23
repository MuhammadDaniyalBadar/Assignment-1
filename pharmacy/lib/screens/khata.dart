import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
import '../lang.dart';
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
        Text(tr('Logon se lena hai'), style: TextStyle(color: C.soft)),
        Text(rupees(owing.fold(0, (a, c) => a + (c['balance'] as int))),
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
        const SizedBox(height: 14),
        FilledButton.icon(
            onPressed: owing.isEmpty ? null : () => push(context, MonthMessages(app)),
            icon: const Icon(Icons.send, size: 18),
            label: Text(tr('Mahine ke message ({0})', [owing.length]))),
      ]),
      Panel(
        title: tr('Customers'),
        action: TextButton.icon(
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: Text(tr('Naya')),
          onPressed: () async {
            final name = TextEditingController(), phone = TextEditingController();
            if (await showForm(context, tr('Naya customer'), [
              TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('Naam'))),
              TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: tr('WhatsApp number'))),
            ], () => app.store.saveCustomer(name.text, phone.text))) {
              app.changed();
            }
          },
        ),
        children: [
          if (all.isEmpty) Empty(Icons.menu_book, tr('Abhi koi customer nahi')),
          for (final c in all)
            ListTile(
              leading: CircleAvatar(
                  backgroundColor: C.mint,
                  foregroundColor: C.deep,
                  child: Text((c['name'] as String)[0], style: const TextStyle(fontWeight: FontWeight.w700))),
              title: Text(c['name'] as String),
              subtitle: Text(c['last'] == '' ? tr('Abhi koi udhaar nahi') : tr('Aakhri: {0}', [dateTime(c['last'] as String)])),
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
                Text(tr('Baqaya'), style: TextStyle(color: C.soft)),
                Text(rupees(c['balance'] as int),
                    style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, fontFeatures: figures)),
                const SizedBox(height: 14),
                Row(spacing: 12, children: [
                  Expanded(
                    child: FilledButton(
                        onPressed: () async {
                          final amount = TextEditingController();
                          if (await showForm(context, tr('Raqam mili'), [
                            NumberField(amount, tr('Kitne diye (Rs)'), decimal: true, autofocus: true),
                          ], () => app.store.takePayment(name, parsePaisa(amount.text) ?? 0))) {
                            app.changed();
                          }
                        },
                        child: Text(tr('Raqam mili'))),
                  ),
                  Expanded(
                    child: OutlinedButton(
                        onPressed: () => sendMessage(context,
                            to: name, phone: c['phone'] as String, text: app.store.monthMessage(c)),
                        child: Text(tr('Message'))),
                  ),
                ]),
              ]),
              Panel(title: tr('Khata'), children: [
                if (rows.isEmpty) Empty(Icons.menu_book, tr('Abhi koi udhaar nahi')),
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
                      'sale' => tr('Bill {0}', [r['number']]),
                      'return' => tr('Wapsi {0}', [r['number']]),
                      _ => tr('Raqam mili'),
                    }),
                    subtitle: Text(dateTime(r['at'] as String)),
                    trailing: Trail([
                          Text(rupees(r['amount'] as int),
                              style: TextStyle(color: (r['amount'] as int) < 0 ? C.green : C.ink)),
                          Text(tr('baqaya {0}', [rupees(r['balance'] as int)]),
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
      appBar: AppBar(title: Text(tr('Mahine ke message'))),
      body: PageList(children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(tr('{0} / {1} WhatsApp mein khul gaye. Har mahine ki 1 tareekh ko ye list tayyar hogi.', [opened.length, owing.length]),
              style: const TextStyle(color: C.soft)),
        ),
        Panel(children: [
          for (final c in owing)
            ListTile(
              leading: IconBox(opened.contains(c['name']) ? Icons.done_all : Icons.schedule_send,
                  tone: opened.contains(c['name']) ? Tone.good : Tone.look),
              title: Text(c['name'] as String),
              subtitle: Text(tr('Baqaya {0}', [rupees(c['balance'] as int)])),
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
    if (await showForm(context, advance ? tr('{0} ne liye', [staff]) : tab == 'ghar' ? tr('Ghar ka kharcha') : tr('Dukaan ka kharcha'), [
      NumberField(amount, tr('Raqam (Rs)'), decimal: true, autofocus: true),
      TextField(
          controller: note, decoration: InputDecoration(labelText: advance ? tr('Wajah (agar ho)') : tr('Kis cheez ka kharcha'))),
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
        segments: [
          ButtonSegment(value: 'ghar', label: Text(tr('Ghar'))),
          ButtonSegment(value: 'larke', label: Text(tr('Larke'))),
          ButtonSegment(value: 'dukaan', label: Text(tr('Dukaan'))),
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
          Text('${monthName(from)}${tr(', ')}${tab == 'ghar' ? tr('Ghar ka kharcha') : tr('Dukaan ka kharcha')}', style: const TextStyle(color: C.soft)),
          Text(rupees(store.spent(from, to, tab)),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, fontFeatures: figures)),
          const SizedBox(height: 4),
          Text(tab == 'ghar' ? tr('Dukaan ke munafe se nahi kaatta') : tr('Munafe se kaat kar bachat banti hai'),
              style: const TextStyle(color: C.soft, fontSize: 13.5)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: add, icon: const Icon(Icons.add), label: Text(tr('Kharcha likhein'))),
        ]),
        Panel(children: [
          if (store.expenses(from, to, tab).isEmpty) Empty(Icons.payments, tr('Is mahine koi kharcha nahi')),
          for (final e in store.expenses(from, to, tab))
            ListTile(
              leading: IconBox(tab == 'ghar' ? Icons.home : Icons.storefront, tone: Tone.quiet),
              title: Text(tr(e['note'] as String)),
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
              if (a['paid'] == true) Tag(tr('Salary de di'), Tone.good),
            ]),
            const SizedBox(height: 8),
            AmountRow(tr('Salary'), rupees(a['salary'] as int)),
            AmountRow(tr('Is mahine liye'), rupees(-(a['advance'] as int))),
            const Divider(),
            AmountRow(tr('Dene hain'), rupees(a['paid'] == true ? 0 : a['left'] as int), bold: true, color: C.green),
            const SizedBox(height: 10),
            Row(spacing: 12, children: [
              Expanded(child: OutlinedButton(onPressed: () => add(a['name'] as String), child: Text(tr('Advance')))),
              Expanded(
                child: FilledButton(
                    onPressed: a['paid'] == true || (a['left'] as int) <= 0
                        ? null
                        : () async {
                            if (await ask(context, tr('{0} ko {1} de diye?', [a['name'], rupees(a['left'] as int)]))) {
                              store.spend('salary', a['left'] as int, '', staff: a['name'] as String);
                              widget.app.changed();
                            }
                          },
                    child: Text(tr('Salary de di'))),
              ),
            ]),
          ]),
        OutlinedButton.icon(
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: Text(tr('Naya larka ya salary badlein')),
          onPressed: () async {
            final name = TextEditingController(), pay = TextEditingController();
            if (await showForm(context, tr('Larke ki salary'), [
              TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('Naam'))),
              NumberField(pay, tr('Mahine ki salary (Rs)'), decimal: true),
            ], () {
              final p = parsePaisa(pay.text) ?? 0;
              if (name.text.trim().isEmpty || p < 1) throw StoreError(tr('Naam aur salary likhein'));
              store.record('staff', {'name': name.text.trim(), 'salary': p});
            })) {
              widget.app.changed();
            }
          },
        ),
      ];
}
