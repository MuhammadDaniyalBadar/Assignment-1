import 'package:flutter/material.dart';

import '../app_state.dart';
import '../store.dart';
import '../ui.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen(this.app, {super.key});
  final AppState app;
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  int daysBack = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.app.store;
    final t = store.dayStart();
    final from = DateTime(t.year, t.month, t.day - daysBack, 2);
    final s = store.summary(from, DateTime(from.year, from.month, from.day + 1, 2));
    final synced = store.meta('synced_at');
    Widget card(String label, String value, [String? note]) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label),
              Text(value, style: Theme.of(context).textTheme.headlineSmall),
              if (note != null) Text(note),
            ]),
          ),
        );
    return ListView(padding: const EdgeInsets.all(12), children: [
      SegmentedButton(
        segments: const [
          ButtonSegment(value: 0, label: Text('Aaj')),
          ButtonSegment(value: 1, label: Text('Kal')),
          ButtonSegment(value: 2, label: Text('Parson')),
        ],
        selected: {daysBack},
        onSelectionChanged: (v) => setState(() => daysBack = v.first),
      ),
      const SizedBox(height: 8),
      card('Sale', rupees(s['sale'] as int),
          '${s['bills']} bill, naqd ${rupees(s['naqd'] as int)}, udhaar ${rupees(s['udhaar'] as int)}'),
      card('Munafa', rupees(s['profit'] as int),
          s['unknown'] == 0 ? null : '${s['unknown']} batch ki khareed ki qeemat abhi nahi aayi'),
      if (widget.app.server != null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text('Is device ka aakhri Sync: ${synced == null ? 'abhi nahi hua' : dateTime(synced)}. '
              'Jis device ka net band ho us ke bill baad mein aayenge.'),
        ),
      for (final a in store.alerts())
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: ListTile(leading: const Icon(Icons.warning_amber), title: Text(a)),
        ),
    ]);
  }
}
