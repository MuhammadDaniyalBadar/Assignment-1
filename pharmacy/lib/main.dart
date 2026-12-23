import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'app_state.dart';
import 'demo.dart';
import 'lang.dart';
import 'screens/bill.dart';
import 'screens/bills.dart';
import 'screens/khata.dart';
import 'screens/login.dart';
import 'screens/maal.dart';
import 'screens/office.dart';
import 'screens/scan.dart';
import 'screens/settings.dart';
import 'screens/stock.dart';
import 'screens/today.dart';
import 'screens/twin.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_KEY');
const demo = _url == '';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  Directory(dir.path).createSync(recursive: true);
  if (!demo) await Supabase.initialize(url: _url, publishableKey: _key);
  final store = Store.open(p.join(dir.path, demo ? 'demo2.db' : 'dukaan.db'));
  if (demo) addSampleData(store);
  runApp(PharmacyApp(AppState(store, demo ? null : SupabaseServer())));
}

class PharmacyApp extends StatelessWidget {
  const PharmacyApp(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) => MaterialApp(
          title: 'Dukaan',
          debugShowCheckedModeBanner: false,
          theme: theme,
          // Urdu also turns the screen right to left.
          locale: Locale(lang == 'ur' ? 'ur' : 'en'),
          supportedLocales: const [Locale('en'), Locale('ur')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: switch (app) {
            _ when !app.signedIn || app.blocked => LoginScreen(app, demo: app.server == null),
            _ when app.unlocked => Home(app),
            _ => PinScreen(app),
          },
        ),
      );
}

typedef Go = void Function(String page);

class AppPage {
  const AppPage(this.id, this._label, this.icon, this.build, {this.staff = false, this.demoOnly = true, this._about = ''});
  final String id, _label, _about;
  String get label => tr(_label);
  String get about => tr(_about);
  final IconData icon;
  final Widget Function(AppState app, Go go) build;
  final bool staff, demoOnly;
}

final _pages = [
  AppPage('home', 'Aaj', Icons.home_rounded, TodayScreen.new, demoOnly: false),
  AppPage('bill', 'Naya bill', Icons.point_of_sale, (a, _) => BillScreen(a), staff: true, demoOnly: false),
  AppPage('bills', 'Bills', Icons.receipt_long, (a, _) => BillsScreen(a),
      staff: true, demoOnly: false, about: 'Purane bill aur wapsi'),
  AppPage('stock', 'Stock', Icons.medication, (a, _) => StockScreen(a), staff: true, demoOnly: false),
  AppPage('udhaar', 'Udhaar', Icons.menu_book, (a, _) => UdhaarScreen(a)),
  AppPage('scan', 'Bill ki tasveer', Icons.document_scanner, (a, _) => ScanScreen(a),
      about: 'Distributor ka bill, tax khud'),
  AppPage('maal', 'Maal aaya', Icons.edit_note, (a, _) => MaalScreen(a),
      demoOnly: false, about: 'Bill haath se, shuru ki ginti'),
  AppPage('order', 'Order', Icons.local_shipping, (a, _) => OrderScreen(a), about: 'Kam stock distributor ko'),
  AppPage('expiry', 'Expiry', Icons.event_busy, (a, _) => ExpiryScreen(a), about: '6, 3 aur 1 mahina pehle'),
  AppPage('cheque', 'Checks', Icons.account_balance, (a, _) => ChequeScreen(a), about: 'Clearing se pehle alert'),
  AppPage('kharcha', 'Kharcha', Icons.payments, (a, _) => KharchaScreen(a), about: 'Ghar, larke aur dukaan'),
  AppPage('summary', 'Raat ki summary', Icons.nightlight_round, (a, _) => SummaryScreen(a), about: 'Sale, munafa, bachat'),
  AppPage('twin', 'Net band test', Icons.wifi_off, (_, _) => TwinScreen(key: ValueKey(lang)), about: 'Do device, ek stock'),
];

class Home extends StatefulWidget {
  const Home(this.app, {super.key});
  final AppState app;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  String id = 'home';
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
    final app = widget.app, owner = app.store.isOwner, isDemo = app.server == null;
    final pages = [
      for (final p in _pages)
        if ((owner || p.staff) && (isDemo || !p.demoOnly)) p
    ];
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final tabs = owner && isDemo
        ? ['home', 'stock', 'bill', 'udhaar', 'more']
        : [for (final p in pages) p.id];
    if (id == 'more' ? wide || !tabs.contains(id) : !pages.any((p) => p.id == id)) id = pages.first.id;
    // A page opened on the computer may not be one of the phone's tabs.
    if (!wide && !tabs.contains(id)) id = tabs.first;

    void go(String to) {
      if (wide || tabs.contains(to)) return setState(() => id = to);
      final page = pages.firstWhere((p) => p.id == to);
      push(
          context,
          ListenableBuilder(
              listenable: app,
              builder: (_, _) => Scaffold(appBar: AppBar(title: Text(page.label)), body: page.build(app, go))));
    }

    final page = pages.where((p) => p.id == id).firstOrNull;
    final title = switch (id) {
      'home' => tr(app.store.meta('shop') ?? 'Dukaan'),
      'more' => tr('Aur'),
      _ => page!.label,
    };
    final bar = AppBar(
      title: Text(title),
      actions: [
        SyncChip(app),
        IconButton(
            tooltip: tr('Settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => push(context, SettingsScreen(app))),
        const SizedBox(width: 4),
      ],
    );
    final body = KeyedSubtree(
      key: ValueKey(id),
      child: page?.build(app, go) ?? _More([for (final p in pages) if (!tabs.contains(p.id)) p], go),
    );
    if (wide) {
      return Scaffold(
        body: Row(children: [
          _SideNav(app, pages, id, go),
          Expanded(child: Scaffold(appBar: bar, body: body)),
        ]),
      );
    }
    return Scaffold(
      appBar: bar,
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tabs.indexOf(id),
        onDestinationSelected: (i) => go(tabs[i]),
        destinations: [
          for (final t in tabs)
            if (t == 'more')
              NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: tr('Aur'))
            else
              NavigationDestination(
                  icon: Icon(pages.firstWhere((p) => p.id == t).icon), label: pages.firstWhere((p) => p.id == t).label)
        ],
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More(this.pages, this.go);
  final List<AppPage> pages;
  final Go go;

  @override
  Widget build(BuildContext context) => PageList(children: [
        Panel(children: [
          for (final p in pages)
            ListTile(
              leading: IconBox(p.icon),
              title: Text(p.label),
              subtitle: Text(p.about),
              trailing: const Icon(Icons.chevron_right, color: C.soft),
              onTap: () => go(p.id),
            ),
        ]),
      ]);
}

class _SideNav extends StatelessWidget {
  const _SideNav(this.app, this.pages, this.selected, this.go);
  final AppState app;
  final List<AppPage> pages;
  final String selected;
  final Go go;

  @override
  Widget build(BuildContext context) => Material(
        color: C.deep,
        child: SizedBox(
          width: 224,
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
                child: Text(brand, style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
              ),
              for (final p in pages)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    selected: p.id == selected,
                    selectedTileColor: const Color(0xFF1E5A46),
                    leading: Icon(p.icon, size: 21, color: p.id == selected ? C.haldi : const Color(0xFFB9D3C6)),
                    title: Text(p.label,
                        style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600)),
                    onTap: () => go(p.id),
                  ),
                ),
            ]),
          ),
        ),
      );
}
