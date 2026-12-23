import 'package:flutter/material.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import '../demo.dart';
import '../lang.dart';
import '../store.dart';
import '../sync.dart';
import '../theme.dart';
import '../ui.dart';

/// Shows the client's main worry on one screen: two devices, the net cut, one medicine.
/// Each side is a real [Store] and the real [syncOnce]; only the server is in memory.
class TwinScreen extends StatefulWidget {
  const TwinScreen({super.key});
  @override
  State<TwinScreen> createState() => _TwinScreenState();
}

class _TwinScreenState extends State<TwinScreen> {
  late DemoServer server;
  late List<(DemoLink, Store)> devices;
  late String med;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    start();
  }

  void close() {
    for (final d in devices) {
      d.$2.db.close();
    }
  }

  @override
  void dispose() {
    close();
    super.dispose();
  }

  Future<void> start() async {
    server = DemoServer();
    devices = [
      for (final (name, code) in [('Mobile', 'M1'), ('Computer', 'C1')])
        (
          DemoLink(server, name),
          Store(sqlite3.openInMemory())
            ..setMeta('role', 'owner')
            ..setMeta('user_name', name)
            ..setMeta('device_code', code)
        )
    ];
    final s = devices.first.$2;
    med = s.saveMedicine(name: 'Panadol', packSize: 10, packPrice: 5000);
    s.receive('opening', [ReceiveLine(medicineId: med, qty: 100, expiry: '2099-01', cost: 40000)]);
    await syncAll();
    if (mounted) setState(() => ready = true);
  }

  Future<void> syncAll() async {
    // Twice, so that the first device also gets what the second one just sent.
    for (var i = 0; i < 2; i++) {
      for (final (link, store) in devices) {
        if (link.online) await syncOnce(store, link);
      }
    }
  }

  Future<void> act(void Function() f) async {
    if (!await guard(context, (_) => f())) return;
    await syncAll();
    if (mounted) setState(() {});
  }

  int stockOf(Store s) => s.stock().single['ok'] as int;

  @override
  Widget build(BuildContext context) {
    if (!ready) return const SizedBox();
    final waiting = devices.fold(0, (a, d) => a + d.$2.unsynced);
    final cards = [for (final (link, store) in devices) Expanded(child: _device(link, store))];
    return PageList(children: [
      Text(tr('Net band karein, dono se bechein, phir net on karein. Stock dono par khud barabar ho jata hai.'),
          style: TextStyle(fontSize: 16, height: 1.45)),
      const SizedBox(height: 16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: cards),
      Panel(padding: const EdgeInsets.all(18), children: [
        Row(children: [
          const IconBox(Icons.dns),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Server ka stock'), style: TextStyle(color: C.soft)),
              Text(waiting == 0 ? tr('Sab ka hisaab barabar hai') : tr('{0} bill abhi raaste mein hain', [waiting]),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
          Text('${server.stock}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, fontFeatures: figures)),
        ]),
      ]),
      OutlinedButton(
          onPressed: () {
            close();
            setState(() => ready = false);
            start();
          },
          child: Text(tr('Dobara shuru karein'))),
      const SizedBox(height: 14),
      Text(
          tr('Yahan do device ek hi screen par dikhaye gaye hain. Bill, stock aur Sync ka code asli hai, server namoone ka hai.'),
          style: TextStyle(color: C.soft, fontSize: 13.5)),
    ]);
  }

  Widget _device(DemoLink link, Store store) => Panel(padding: const EdgeInsets.all(16), children: [
        Text(tr(link.name), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(tr('Panadol stock'), style: TextStyle(color: C.soft, fontSize: 13)),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Align(
            key: ValueKey(stockOf(store)),
            alignment: AlignmentDirectional.centerStart,
            child: Text('${stockOf(store)}',
                style: const TextStyle(fontSize: 44, height: 1.15, fontWeight: FontWeight.w700, fontFeatures: figures)),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Tag(store.unsynced == 0 ? tr('Sync ho gaya') : tr('{0} bill baqi', [store.unsynced]),
              store.unsynced == 0 ? Tone.good : Tone.look),
        ),
        const SizedBox(height: 12),
        for (final n in [5, 3])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton(onPressed: () => act(() => store.sell({med: n})), child: Text(tr('{0} bechein', [n]))),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(link.online ? tr('Net on') : tr('Net band')),
          value: link.online,
          onChanged: (v) => act(() => link.online = v),
        ),
      ]);
}
