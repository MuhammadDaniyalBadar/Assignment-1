import 'package:flutter/material.dart';

import '../app_state.dart';
import '../khata.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';

/// The owner's first screen: today's money, the week, and what needs doing.
class TodayScreen extends StatefulWidget {
  const TodayScreen(this.app, this.go, {super.key});
  final AppState app;
  final void Function(String page) go;
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  int back = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.app.store;
    DateTime day(int n) {
      final t = store.dayStart();
      return DateTime(t.year, t.month, t.day - n, 2);
    }

    final s = store.daySummary(day(back));
    final hero = _Hero(
      s,
      title: back == 0 ? 'Aaj' : '${dayName(day(back))}, ${dayMonth(day(back))}',
      week: [for (var n = 6; n >= 0; n--) (day(n), store.daySummary(day(n))['sale'] as int)],
      selected: 6 - back,
      onPick: (i) => setState(() => back = 6 - i),
    );
    final money = Panel(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), children: [
      AmountRow('Naqd', rupees(s['naqd'] as int)),
      AmountRow('Udhaar', rupees(s['udhaar'] as int)),
      if (widget.app.server == null) ...[
        AmountRow('Udhaar wapas mila', rupees(s['received'] as int)),
        const Divider(),
        AmountRow('Munafa', rupees(s['profit'] as int)),
        AmountRow('Dukaan ka kharcha', '- ${rupees(s['kharcha'] as int)}'),
        AmountRow('Bachat', rupees(s['bachat'] as int), bold: true, color: (s['bachat'] as int) < 0 ? C.red : C.green),
      ],
      if (s['unknown'] != 0) Text('${s['unknown']} batch ki khareed ki qeemat abhi nahi aayi'),
    ]);
    final todo = _todo(store);
    final list = Panel(title: 'Aaj ke kaam', children: [
      if (todo.isEmpty) const Empty(Icons.task_alt, 'Sab theek hai, abhi koi kaam nahi'),
      for (final (icon, tone, title, note, page) in todo)
        ListTile(
          leading: IconBox(icon, tone: tone),
          title: Text(title),
          subtitle: Text(note),
          trailing: page == null ? null : const Icon(Icons.chevron_right, color: C.soft),
          onTap: page == null ? null : () => widget.go(page),
        ),
    ]);
    final synced = store.meta('synced_at');
    final foot = widget.app.server == null
        ? null
        : Text('Is device ka aakhri Sync: ${synced == null ? 'abhi nahi hua' : dateTime(synced)}. '
            'Jis device ka net band ho us ke bill baad mein aayenge.');
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth < 860
          ? PageList(children: [hero, const SizedBox(height: 16), list, money, ?foot])
          : PageList(width: 1080, children: [
              hero,
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
                Expanded(flex: 3, child: list),
                Expanded(flex: 2, child: Padding(padding: const EdgeInsets.only(top: 34), child: money)),
              ]),
              ?foot,
            ]),
    );
  }

  List<(IconData, Tone, String, String, String?)> _todo(Store store) {
    final now = store.clock();
    return [
      for (final a in store.alerts()) (Icons.warning_amber, Tone.bad, 'Stock dekh lein', a, null),
      if (widget.app.server == null) ...[
        for (final c in store.cheques())
          if ((c['clearing'] as DateTime).difference(now).inDays < 4)
            (
              Icons.account_balance, Tone.look, '${c['payee']} ka check: ${rupees(c['amount'] as int)}',
              '${dayName(c['clearing'] as DateTime)} ${dayMonth(c['clearing'] as DateTime)} ko clear hoga', 'cheque',
            ),
        for (final MapEntry(key: d, value: l) in store.toOrder().entries)
          (Icons.local_shipping, Tone.look, '$d ko order bhejein', '${l.length} dawaiyan kam hain', 'order'),
        if (store.expiring(3) case final e when e.isNotEmpty)
          (Icons.event_busy, Tone.look, '${e.length} batch 3 mahine mein expire', 'Distributor ko list bhejein', 'expiry'),
        if (store.customers().where((c) => (c['balance'] as int) > 0).toList() case final c when c.isNotEmpty)
          (
            Icons.menu_book, Tone.good, '${c.length} customers ka udhaar',
            'Kul ${rupees(c.fold(0, (a, x) => a + (x['balance'] as int)))}, message 1 tareekh ko', 'udhaar',
          ),
        (Icons.nightlight_round, Tone.good, 'Raat ki summary', 'Raat 2 baje tayyar hoti hai, abhi bhi dekh sakte hain', 'summary'),
      ],
    ];
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.s, {required this.title, required this.week, required this.selected, required this.onPick});
  final Json s;
  final String title;
  final List<(DateTime, int)> week;
  final int selected;
  final void Function(int) onPick;

  @override
  Widget build(BuildContext context) {
    const faint = Color(0xFFB9D3C6);
    final top = week.fold(1, (a, w) => w.$2 > a ? w.$2 : a);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final numbers = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('$title ka munafa', style: const TextStyle(color: faint, fontSize: 15)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(rupees(((s['profit'] as int) / 100).round() * 100),
            style: const TextStyle(
                color: Colors.white, fontSize: 42, height: 1.2, fontWeight: FontWeight.w700, fontFeatures: figures)),
      ),
      const SizedBox(height: 6),
      Text('Sale ${rupees(s['sale'] as int)}, ${s['bills']} bill',
          style: const TextStyle(color: Colors.white, fontSize: 15, fontFeatures: figures)),
    ]);
    final bars = SizedBox(
      height: 118,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, (d, sale)) in week.indexed)
          Expanded(
            child: Semantics(
              button: true,
              label: '${dayName(d)} ki sale ${rupees(sale)}',
              excludeSemantics: true,
              child: Tooltip(
                message: '${dayName(d)}: ${rupees(sale)}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onPick(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: FractionallySizedBox(
                          alignment: Alignment.bottomCenter,
                          heightFactor: (.06 + .94 * sale / top).clamp(.06, 1),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: i == selected ? C.haldi : const Color(0xFF2F6B56),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(i == 6 ? 'Aaj' : dayShort(d),
                          textAlign: TextAlign.center, softWrap: false, overflow: TextOverflow.visible,
                          style: TextStyle(
                              color: i == selected ? Colors.white : faint, fontSize: 12, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
    return Material(
      color: C.deep,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
        child: wide
            ? Row(children: [Expanded(child: numbers), const SizedBox(width: 24), Expanded(child: bars)])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [numbers, const SizedBox(height: 14), bars]),
      ),
    );
  }
}
