import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/store.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

/// Every entry has exactly its own moves, and every confirmed bill is there.
void verify(Database db, Set<String> confirmed) {
  expect(db.select('pragma integrity_check').single.values.single, 'ok');
  final ids = {for (final r in db.select('select id from entries')) r['id'] as String};
  expect(ids.containsAll(confirmed), true, reason: 'a confirmed bill is missing');
  expect(db.select('''
    select e.id from entries e left join moves m on m.entry_id = e.id
    where e.kind in ('sale', 'return') group by e.id
    having coalesce(sum(m.qty), 0) <> (select sum(json_extract(x.value, '\$.qty')) from json_each(e.body, '\$.moves') x)
      or count(m.idx) <> json_array_length(e.body, '\$.moves')'''), isEmpty);
  expect(db.select('select 1 from moves where entry_id not in (select id from entries)'), isEmpty);
}

Future<void> killLoop(int kills) async {
  final dir = Directory.systemTemp.createTempSync('crash');
  final path = '${dir.path}/shop.db';
  final s = ownerStore(sqlite3.open(path));
  final med = s.saveMedicine(name: 'Panadol', packSize: 10, packPrice: 5000);
  s.receive('opening', [
    for (final e in ['2098-01', '2099-01'])
      ReceiveLine(medicineId: med, qty: e == '2098-01' ? 1000 : 100000000, expiry: e, cost: 100)
  ]);
  s.db.close();

  final rnd = Random();
  final confirmed = <String>{};
  for (var i = 0; i < kills; i++) {
    final p = await Process.start('dart', ['run', 'tool/crash_worker.dart', path]);
    final err = p.stderr.transform(utf8.decoder).join();
    var armed = false;
    await for (final id in p.stdout.transform(utf8.decoder).transform(const LineSplitter())) {
      if (id.length != 36) continue;
      confirmed.add(id);
      if (!armed) {
        armed = true;
        Future.delayed(Duration(microseconds: rnd.nextInt(60000)),
            () => Process.runSync('pkill', ['-9', '-f', 'crash_worker.dart $path']));
      }
    }
    expect(armed, true, reason: await err);
    final db = sqlite3.open(path);
    verify(db, confirmed);
    db.close();
  }
  printOnFailure('${confirmed.length} bills');
  expect(confirmed.length, greaterThan(10));
  dir.deleteSync(recursive: true);
}

void main() {
  // Five shops at once, five kills each.
  test('kill -9 during saves', () => Future.wait([for (var i = 0; i < 5; i++) killLoop(5)]),
      timeout: const Timeout(Duration(minutes: 3)));

  test('a failure at every single write leaves all or nothing', () {
    final s = ownerStore();
    final med = s.saveMedicine(name: 'Panadol', packSize: 10, packPrice: 5000);
    s.receive('opening', [
      for (final e in ['2098-01', '2099-01']) ReceiveLine(medicineId: med, qty: 5, expiry: e, cost: 100)
    ]);
    for (final (table, event) in [('entries', 'insert'), ('moves', 'insert'), ('meta', 'insert'), ('meta', 'delete')]) {
      s.setMeta('draft', 'x');
      s.db.execute("create temp trigger boom after $event on main.$table begin select raise(abort, 'light gayi'); end");
      expect(() => s.sell({med: 7}), throwsA(isA<SqliteException>()), reason: '$event $table');
      s.db.execute('drop trigger boom');
      verify(s.db, {});
      expect(units(s, med), 10);
      expect(s.meta('draft'), 'x');
    }
    s.sell({med: 7});
    expect(units(s, med), 3);
  });
}
