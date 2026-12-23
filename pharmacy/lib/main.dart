import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'app_state.dart';
import 'screens/bill.dart';
import 'screens/bills.dart';
import 'screens/login.dart';
import 'screens/maal.dart';
import 'screens/settings.dart';
import 'screens/stock.dart';
import 'screens/today.dart';
import 'store.dart';
import 'ui.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');
const demo = _url == '';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  Directory(dir.path).createSync(recursive: true);
  if (!demo) await Supabase.initialize(url: _url, publishableKey: _key);
  final store = Store.open(p.join(dir.path, demo ? 'demo.db' : 'dukaan.db'));
  if (demo) addSampleData(store);
  runApp(PharmacyApp(AppState(store, demo ? null : SupabaseServer())));
}

void addSampleData(Store s) {
  if (s.medicines().isNotEmpty) return;
  s.setMeta('role', 'owner');
  s.setMeta('user_name', 'Maalik');
  final year = DateTime.now().year;
  for (final (name, company, unit, pack, price, qty, expiry) in [
    ('Panadol 500mg', 'GSK', 'goli', 200, 76000, 1000, '${year + 2}-04'),
    ('Loprin 75mg', 'Highnoon', 'goli', 30, 8500, 300, '${year + 1}-10'),
    ('Flagyl 400mg', 'Sanofi', 'goli', 20, 10400, 160, '${year + 2}-04'),
    ('Risek 20mg', 'Getz', 'goli', 14, 39500, 56, '${year + 1}-10'),
    ('Calpol Syrup', 'GSK', 'bottle', 1, 11500, 14, '${year + 1}-11'),
    ('Hydryllin Syrup', 'Searle', 'bottle', 1, 12400, 3, '${year + 1}-06'),
  ]) {
    final id = s.saveMedicine(name: name, company: company, unit: unit, packSize: pack, packPrice: price);
    s.receive('opening',
        [ReceiveLine(medicineId: id, qty: qty, expiry: expiry, cost: price * qty * 85 ~/ (pack * 100))]);
  }
}

class PharmacyApp extends StatelessWidget {
  const PharmacyApp(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Dukaan',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1D4E89)),
          inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
        ),
        home: ListenableBuilder(
          listenable: app,
          builder: (context, _) => switch (app) {
            _ when !app.signedIn || app.blocked => LoginScreen(app, demo: app.server == null),
            _ when app.unlocked => Home(app),
            _ => PinScreen(app),
          },
        ),
      );
}

class Home extends StatefulWidget {
  const Home(this.app, {super.key});
  final AppState app;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int index = 0;
  DateTime? hiddenAt;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () => hiddenAt = DateTime.now(),
      onShow: () {
        if (hiddenAt != null && DateTime.now().difference(hiddenAt!).inMinutes >= 10) widget.app.lock();
        widget.app.sync();
      },
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final pages = [
      if (app.store.isOwner) ('Aaj', Icons.today, TodayScreen(app)),
      ('Naya bill', Icons.point_of_sale, BillScreen(app)),
      ('Bills', Icons.receipt_long, BillsScreen(app)),
      ('Stock', Icons.medication, StockScreen(app)),
      if (app.store.isOwner) ('Maal aaya', Icons.local_shipping, MaalScreen(app)),
    ];
    final i = index.clamp(0, pages.length - 1);
    final wide = MediaQuery.sizeOf(context).width >= 800;
    void go(int v) => setState(() => index = v);
    return Scaffold(
      appBar: AppBar(
        title: Text(pages[i].$1),
        actions: [
          SyncChip(app),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => push(context, SettingsScreen(app)),
          ),
        ],
      ),
      body: Row(children: [
        if (wide)
          NavigationRail(
            labelType: NavigationRailLabelType.all,
            selectedIndex: i,
            onDestinationSelected: go,
            destinations: [
              for (final (label, icon, _) in pages) NavigationRailDestination(icon: Icon(icon), label: Text(label))
            ],
          ),
        Expanded(child: KeyedSubtree(key: ValueKey(pages[i].$1), child: pages[i].$3)),
      ]),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: i,
              onDestinationSelected: go,
              destinations: [
                for (final (label, icon, _) in pages) NavigationDestination(icon: Icon(icon), label: label)
              ],
            ),
    );
  }
}
