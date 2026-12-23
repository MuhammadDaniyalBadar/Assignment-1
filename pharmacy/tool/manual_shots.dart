// Pictures for docs/manual. Run: SHOTS=/some/folder flutter test tool/manual_shots.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/app_state.dart';
import 'package:pharmacy/demo.dart';
import 'package:pharmacy/main.dart';
import 'package:pharmacy/store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final out = Platform.environment['SHOTS']!;
  WidgetController.hitTestWarningShouldBeFatal = true;
  testWidgets('shots', (t) async {
    await t.runAsync(() async {
      Future<void> font(String family, List<String> files) async {
        final f = FontLoader(family);
        for (final p in files) {
          f.addFont(File(p).readAsBytes().then(ByteData.sublistView));
        }
        await f.load();
      }

      for (final x in ['Onest', 'Vazirmatn']) {
        await font(x, [for (final w in ['400Regular', '500Medium', '600SemiBold', '700Bold']) 'assets/fonts/${x}_$w.ttf']);
      }
      final flutter = File(Platform.resolvedExecutable).parent.path.split('/bin/cache').first;
      await font('MaterialIcons', ['$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
    });
    debugDisableShadows = false;
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(780, 1600);
    final store = Store(sqlite3.openInMemory());
    addSampleData(store);
    final app = AppState(store, null);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: PharmacyApp(app)));
    await t.pumpAndSettle();

    Future<void> shot(String name) async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final i = await b.toImage(pixelRatio: 2);
        final d = await i.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    Future<void> tap(Finder f) async {
      for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView).last, const Offset(0, -200));
        await t.pumpAndSettle();
      }
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> tab(String s) => tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(s)));
    Future<void> back() => tap(find.byType(BackButton).last);
    Future<void> type(String label, String v) async {
      await t.enterText(find.widgetWithText(TextField, label).last, v);
      await t.pumpAndSettle();
    }

    Future<void> open(String s) async {
      await tab('Aur');
      await tap(find.widgetWithText(ListTile, s).first);
    }

    await shot('login');
    await tap(find.text('Maalik ban kar dekhein'));
    await shot('aaj');

    await tab('Naya bill');
    await tap(find.text('Augmentin 625mg'));
    await type('Dabba', '2');
    await shot('bill-tadaad');
    await tap(find.text('Theek hai'));
    await tap(find.text('Calpol Syrup'));
    await type('bottle', '1');
    await tap(find.text('Theek hai'));
    await tap(find.byType(Switch));
    await type('Customer ka naam', 'Haji');
    await tap(find.text('Haji Aslam').last);
    await shot('bill');
    await tap(find.text('Bill save'));
    await shot('bill-save');
    await tap(find.text('Agla bill'));

    await open('Bills');
    await shot('bills');
    await tap(find.byType(ListTile).first);
    await tap(find.text('Wapsi').first);
    await type('Dabba', '1');
    await tap(find.text('Theek hai'));
    await shot('wapsi');
    await back();
    await back();

    await tab('Stock');
    await shot('stock');
    await tap(find.text('Nayi dawa'));
    await shot('nayi-dawa');
    await tap(find.text('Rehne dein'));
    await tap(find.text('Brufen 400mg'));
    await shot('dawa');
    await tap(find.text('Ginti').first);
    await shot('ginti');
    await tap(find.text('Rehne dein'));
    await back();

    await tab('Udhaar');
    await shot('udhaar');
    await tap(find.byType(ListTile).first);
    await shot('customer');
    await tap(find.text('Message'));
    await shot('message');
    await t.tapAt(const Offset(195, 60));
    await t.pumpAndSettle();
    await back();
    await tab('Aaj');
    await tab('Udhaar');
    await tap(find.byIcon(Icons.send));
    await shot('mahine');
    await back();

    await open('Bill ki tasveer');
    await shot('tasveer');
    await tap(find.text('City Pharma'));
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    await shot('tasveer-jaanch');
    await back();

    await open('Maal aaya');
    await type('Distributor', 'UDL');
    await type('Bill number', '4471');
    await tap(find.text('Dawa daalein'));
    await tap(find.text('Brufen 400mg'));
    await type('Dabba', '10');
    await type('Expiry mahina', '6');
    await type('Expiry saal', '2028');
    await type('Is line ki kul khareed, tax samet (Rs)', '1240');
    await shot('maal-line');
    await tap(find.text('Daalein'));
    await type('Bill par likhi kul raqam (Rs)', '1240');
    await shot('maal');
    await back();

    for (final (page, name) in [('Order', 'order'), ('Expiry', 'expiry'), ('Checks', 'checks'), ('Kharcha', 'kharcha'), ('Raat ki summary', 'summary')]) {
      await open(page);
      await shot(name);
      if (page == 'Checks') {
        await tap(find.text('Naya check'));
        await shot('naya-check');
        await t.tapAt(const Offset(195, 30));
        await t.pumpAndSettle();
      }
      if (page == 'Kharcha') {
        await tap(find.text('Larke'));
        await shot('larke');
      }
      await back();
    }

    await open('Net band test');
    await tap(find.byType(Switch).first);
    await tap(find.text('5 bechein').first);
    await tap(find.text('3 bechein').last);
    await shot('net-band');
    await tap(find.byType(Switch).first);
    await shot('net-on');
    await back();
    await tab('Aur');
    await shot('aur');
    await tap(find.byIcon(Icons.settings_outlined));
    await shot('settings');
    await back();

    app.demoUser('staff');
    await t.pumpAndSettle();
    await shot('larka');
    app.demoUser('owner');
    t.view.physicalSize = const Size(2560, 1500);
    await t.pumpAndSettle();
    await tap(find.descendant(of: find.byType(ListTile), matching: find.text('Aaj')).first);
    await shot('computer');
    await t.pumpWidget(const SizedBox());
    app.dispose();
    debugDisableShadows = true;
  });
}
