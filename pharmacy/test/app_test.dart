import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/app_state.dart';
import 'package:pharmacy/main.dart';
import 'package:pharmacy/store.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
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
      expect(find.textContaining('D1-0001 save ho gaya'), findsOneWidget);
      await tap(find.text('Naya bill').last);

      await tap(find.text('Bills'));
      await tap(find.text('D1-0001'));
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
      for (final page in ['Aaj', 'Maal aaya', 'Stock']) {
        await tap(find.text(page).last);
      }
      await tap(find.text('Loprin 75mg'));
      expect(find.text('Ginti'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
}
