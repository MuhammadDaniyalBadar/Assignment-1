import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/app_state.dart';
import 'package:pharmacy/demo.dart';
import 'package:pharmacy/lang.dart';
import 'package:pharmacy/main.dart';
import 'package:pharmacy/store.dart';
import 'package:pharmacy/ui.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  // The real font: the test one is about twice as wide.
  setUpAll(() async {
    for (final family in ['Onest', 'Vazirmatn']) {
      final font = FontLoader(family);
      for (final w in ['400Regular', '500Medium', '600SemiBold', '700Bold']) {
        font.addFont(File('assets/fonts/${family}_$w.ttf').readAsBytes().then(ByteData.sublistView));
      }
      await font.load();
    }
  });
  setUp(() => lang = 'roman');

  test('every line is in three languages with the same blanks', () {
    Set<String> blanks(String s) => {for (final m in RegExp(r'\{\d+\}').allMatches(s)) m[0]!};
    words.forEach((roman, w) {
      expect(blanks(w.$1), blanks(roman), reason: roman);
      expect(blanks(w.$2), blanks(roman), reason: roman);
    });
    lang = 'en';
    expect(quantity({'pack_size': 10, 'unit': 'goli'}, 21), '2 boxes + 1 tablet');
    lang = 'ur';
    expect(quantity({'pack_size': 10, 'unit': 'goli'}, 21), '2 ڈبے + 1 گولی');
  });

  testWidgets('the language is chosen on the first screen and kept', (t) async {
    final store = Store(sqlite3.openInMemory());
    addSampleData(store);
    final app = AppState(store, null);
    await t.pumpWidget(PharmacyApp(app));
    await t.tap(find.text('اردو'));
    await t.pumpAndSettle();
    expect(find.text('مالک بن کر دیکھیں'), findsOneWidget);
    expect(Directionality.of(t.element(find.text('مالک بن کر دیکھیں'))), TextDirection.rtl);
    resetDemo(store);
    lang = 'roman';
    final again = AppState(store, null);
    expect(lang, 'ur');
    app.dispose();
    again.dispose();
    await t.pumpWidget(const SizedBox());
  });

  for (final size in const [Size(360, 640), Size(1280, 720)]) {
    testWidgets('bill, unfinished bill, wapsi and roles at ${size.width}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = Store(sqlite3.openInMemory());
      addSampleData(store);
      var app = AppState(store, null);
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.pumpWidget(PharmacyApp(app));
      await tap(find.text('Larka ban kar dekhein'));
      expect(find.text('Aaj'), findsNothing);
      expect(find.text('Maal aaya'), findsNothing);

      await t.enterText(find.widgetWithText(TextField, 'Dawa ya company dhoondein'), 'lopr');
      await t.pumpAndSettle();
      await tap(find.text('Loprin 75mg'));
      await t.enterText(find.widgetWithText(TextField, 'goli'), '7');
      await t.pump();
      await tap(find.text('Theek hai'));
      expect(find.text('Kul Rs 19.83'), findsOneWidget);

      // The app dies here and is opened again.
      await t.pumpWidget(const SizedBox());
      app.dispose();
      app = AppState(store, null)..unlocked = true;
      await t.pumpWidget(PharmacyApp(app));
      await t.pumpAndSettle();
      expect(find.text('Kul Rs 19.83'), findsOneWidget);
      await tap(find.text('Bill save'));
      expect(find.textContaining('save ho gaya'), findsOneWidget);
      final number = store.bills().first['body']['number'] as String;
      await tap(find.text('Agla bill'));

      await tap(find.text('Bills'));
      await tap(find.text(number));
      await tap(find.text('Wapsi'));
      await tap(find.text('Theek hai'));
      await tap(find.text('Wapsi save'));
      expect(find.textContaining('Rs 19.83 customer ko wapas'), findsOneWidget);
      await tap(find.text('Theek hai'));
      expect(find.text('Poora wapas'), findsOneWidget);
      await tap(find.byType(BackButton));

      await tap(find.text('Stock'));
      expect(find.text('Nayi dawa'), findsNothing);
      app.demoUser('owner');
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Dawa ya company dhoondein'), 'lopr');
      await t.pumpAndSettle();
      await tap(find.text('Loprin 75mg'));
      expect(find.text('Ginti'), findsWidgets);
      await t.pumpWidget(const SizedBox());
      app.dispose();
    });
  }

  // An overflow or an exception on any page fails the test.
  for (final (size, scale, language) in const [
    (Size(360, 640), 1.0, 'roman'), (Size(360, 640), 1.4, 'roman'), (Size(820, 700), 1.0, 'roman'), (Size(1366, 768), 1.0, 'roman'),
    (Size(360, 640), 1.0, 'en'), (Size(360, 640), 1.4, 'en'), (Size(820, 700), 1.0, 'en'), (Size(1366, 768), 1.0, 'en'),
    (Size(360, 640), 1.0, 'ur'), (Size(360, 640), 1.4, 'ur'), (Size(820, 700), 1.0, 'ur'), (Size(1366, 768), 1.0, 'ur'),
  ]) {
    testWidgets('every owner page at ${size.width}, text x$scale, $language', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final store = Store(sqlite3.openInMemory());
      addSampleData(store);
      final app = AppState(store, null)..demoUser('owner')..setLang(language);
      await t.pumpWidget(PharmacyApp(app));
      await t.pumpAndSettle();
      // Nothing on the screen may still be waiting for its translation.
      void look() {
        for (final w in t.widgetList<Text>(find.byType(Text))) {
          final s = w.data ?? '';
          expect(s == brand || words[s] == null || tr(s) == s, isTrue, reason: 'not translated: $s');
        }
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
        look();
      }

      Future<void> scroll() async {
        final list = find.byType(Scrollable).hitTestable();
        if (list.evaluate().isNotEmpty) await t.drag(list.last, const Offset(0, -900), warnIfMissed: false);
        await t.pumpAndSettle();
      }

      final wide = size.width >= 800;
      Finder nav(String label) => find.descendant(
          of: wide ? find.byType(ListTile) : find.byType(NavigationBar), matching: find.text(tr(label)));
      for (final tab in ['Stock', 'Naya bill', 'Udhaar', 'Aaj']) {
        await tap(nav(tab).first);
        await scroll();
      }
      for (final page in ['Bills', 'Bill ki tasveer', 'Maal aaya', 'Order', 'Expiry', 'Checks', 'Kharcha', 'Raat ki summary', 'Net band test']) {
        if (!wide) await tap(nav('Aur'));
        await tap(find.widgetWithText(ListTile, tr(page)).first);
        if (page == 'Bill ki tasveer') {
          await tap(find.text('City Pharma'));
          await t.pump(const Duration(seconds: 2));
          await t.pumpAndSettle();
          final before = store.records('purchase').length;
          await tap(find.byType(CheckboxListTile));
          await tap(find.text(tr('Theek hai, stock mein daalein')));
          expect(store.records('purchase').length, before + 1);
          await t.pump(const Duration(seconds: 5));
        }
        if (page == 'Kharcha') await tap(find.text(tr('Larke')));
        if (page == 'Net band test') {
          await tap(find.byType(Switch).first);
          await tap(find.text(tr('{0} bechein', [5])).first);
          await tap(find.text(tr('{0} bechein', [3])).last);
          expect(find.text('95'), findsOneWidget);
          await tap(find.byType(Switch).first);
          expect(find.text('92'), findsNWidgets(3));
        }
        await scroll();
        if (!wide) await tap(find.byType(BackButton));
      }
      await tap(nav('Udhaar').first);
      await tap(find.widgetWithIcon(FilledButton, Icons.send));
      await tap(find.byIcon(Icons.schedule_send).first);
      expect(find.text(tr('WhatsApp par bhejein')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
}
