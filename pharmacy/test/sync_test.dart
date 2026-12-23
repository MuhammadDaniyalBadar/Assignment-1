import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/store.dart';
import 'package:pharmacy/sync.dart';
import 'package:postgres/postgres.dart';
import 'package:uuid/uuid.dart';

import 'helpers.dart';

void main() {
  late Connection db;
  late Shop shop;
  late Store owner, a, b;
  late String med;

  setUpAll(() async => db = await PgServer.connect());
  tearDownAll(() => db.close());
  setUp(() async {
    shop = await Shop.create(db);
    owner = await shop.device(shop.owner);
    med = owner.saveMedicine(name: 'Panadol', packSize: 10, packPrice: 5000);
    owner.receive('opening', [ReceiveLine(medicineId: med, qty: 1000, expiry: '2099-01', cost: 400000)]);
    await syncOnce(owner, shop.owner);
    a = await shop.device(shop.staff);
    b = await shop.device(shop.staff, mobile: false);
  });

  Future<void> syncAll() async {
    for (var i = 0; i < 2; i++) {
      await syncOnce(a, shop.staff);
      await syncOnce(b, shop.staff);
      await syncOnce(owner, shop.owner);
    }
  }

  Future<int> serverStock() async => ((await shop.owner.call('stock_check') as Map)['stock'] as Map)
      .values
      .fold<int>(0, (x, y) => x + (y as int));

  test('two devices offline, same medicine', () async {
    expect([a.meta('device_code'), b.meta('device_code')], ['M2', 'C1']);
    a.sell({med: 5});
    b.sell({med: 3});
    await syncAll();
    for (final s in [a, b, owner]) {
      expect(units(s, med), 992);
      expect(s.unsynced, 0);
      expect(s.alerts(), isEmpty);
    }
    expect(await serverStock(), 992);
    expect(a.bills().map((x) => x['body']['number']).toSet(), {'M2-0001', 'C1-0001'});
  });

  test('rush: 200 bills, net dropping before and after the server saves', () async {
    final rnd = Random(7);
    var sold = 0;
    for (var i = 0; i < 200; i++) {
      final s = i.isEven ? a : b;
      final q = 1 + rnd.nextInt(4);
      s.sell({med: q});
      sold += q;
      if (i % 10 == 0) {
        shop.staff.failBefore = rnd.nextBool();
        shop.staff.failAfter = !shop.staff.failBefore;
        await expectLater(syncOnce(s, shop.staff), throwsException);
        // The push itself reaches the server and only its answer is lost.
        await expectLater(
            shop.staff.call('push', {'p_device': s.meta('device_id'), 'p_entries': s.pending()}), throwsException);
        shop.staff.failBefore = shop.staff.failAfter = false;
      }
    }
    await syncAll();
    for (final s in [a, b, owner]) {
      expect(units(s, med), 1000 - sold);
      expect(s.bills(limit: 999).length, 200);
    }
    expect(await serverStock(), 1000 - sold);
  });

  test('same bill sent 10 times counts once; changed body under one id is refused', () async {
    a.sell({med: 5});
    final p = a.pending();
    for (var i = 0; i < 10; i++) {
      final r = await shop.staff.call('push', {'p_device': a.meta('device_id'), 'p_entries': p}) as List;
      expect(r.single['error'], null);
    }
    expect(await serverStock(), 995);
    p.single['body']['total'] = 1;
    final r = await shop.staff.call('push', {'p_device': a.meta('device_id'), 'p_entries': p}) as List;
    expect(r.single['error'], 'id_reused');
  });

  test('parallel pushes: every device sees every bill', () async {
    final db2 = await PgServer.connect();
    final other = PgServer(db2, shop.staff.user);
    for (var i = 0; i < 20; i++) {
      a.sell({med: 1});
      b.sell({med: 1});
      await Future.wait([syncOnce(a, shop.staff), syncOnce(b, other)]);
    }
    await db2.close();
    await syncAll();
    expect([units(a, med), units(b, med), units(owner, med)], [960, 960, 960]);
  });

  test('staff never receives cost, and the server refuses staff purchases', () async {
    for (final s in [a, b]) {
      expect(s.db.select("select * from entries where kind = 'cost' or body like '%400000%'"), isEmpty);
      expect(s.db.select('select * from costs'), isEmpty);
    }
    final id = const Uuid().v4();
    for (final e in [
      {'id': id, 'kind': 'cost', 'body': {'author': shop.staff.user, 'batches': []}},
      {'id': id, 'kind': 'sale', 'body': {'author': shop.owner.user, 'moves': []}},
      {
        'id': id, 'kind': 'sale',
        'body': {'author': shop.staff.user, 'moves': [
          {'batch_id': a.batches(med).single['id'], 'medicine_id': med, 'bucket': 'ok', 'qty': 99000}
        ]}
      },
    ]) {
      final r = await shop.staff.call('push', {'p_device': a.meta('device_id'), 'p_entries': [e]}) as List;
      expect(r.single['error'], isNotNull);
    }
    expect(await serverStock(), 1000);
    await expectLater(shop.staff.call('list_members'), throwsA(isA<ServerException>()));
    for (final t in ['entries', 'members', 'moves', 'join_codes']) {
      await expectLater(
          db.runTx((tx) async {
            await tx.execute('set local role authenticated');
            await tx.execute('select * from public.$t');
          }),
          throwsA(isA<ServerException>()));
    }
  });

  test('another shop sees nothing and cannot use our device or batches', () async {
    final other = await Shop.create(db);
    final d = await other.device(other.owner);
    await expectLater(syncOnce(a, other.owner), throwsA(isA<StoreError>()));
    expect(d.stock(), isEmpty);
    a.sell({med: 1});
    await expectLater(
        other.owner.call('push', {'p_device': a.meta('device_id'), 'p_entries': a.pending()}),
        throwsA(isA<ServerException>()));
    final r = await other.owner.call('push', {'p_device': d.meta('device_id'), 'p_entries': a.pending()}) as List;
    expect(r.single['error'], 'unknown_batch');
    await syncAll();
    expect(await serverStock(), 999);
  });

  test('one bad entry is marked, later bills still go, owner is told', () async {
    a.db.execute("insert into entries (id, kind, body) values (?, 'sale', ?)",
        [const Uuid().v4(), '{"author":"${shop.staff.user}","number":"M2-BAD","moves":[]}']);
    a.sell({med: 5});
    await syncAll();
    expect(await serverStock(), 995);
    expect(a.unsynced, 1);
    expect(owner.alerts().single, contains('M2-BAD'));
  });

  test('last goli sold twice, and one bill returned twice, offline', () async {
    owner.count(owner.batches(med).single['id'] as String, 1, 'ginti');
    await syncAll();
    final id = a.sell({med: 1});
    b.sell({med: 1});
    await syncAll();
    expect(units(owner, med), -1);
    expect(owner.alerts().single, contains('-1'));
    a.takeBack(id, [ReturnLine(med, 1)]);
    b.takeBack(id, [ReturnLine(med, 1)]);
    await syncAll();
    expect(owner.alerts().single, contains('bill se zyada wapsi'));
    expect([units(a, med), units(b, med), await serverStock()], [1, 1, 1]);
  });

  test('wrong clock does not change stock', () async {
    final c = await shop.device(shop.staff, clock: () => DateTime(2019));
    c.sell({med: 4});
    a.sell({med: 6});
    await syncOnce(c, shop.staff);
    await syncAll();
    await syncOnce(c, shop.staff);
    expect([units(a, med), units(c, med), units(owner, med)], [990, 990, 990]);
  });

  test('price edits: the last to reach the server wins everywhere', () async {
    final o2 = await shop.device(shop.owner);
    owner.saveMedicine(id: med, name: 'Panadol', packSize: 10, packPrice: 6000);
    o2.saveMedicine(id: med, name: 'Panadol', packSize: 10, packPrice: 7000);
    await syncOnce(o2, shop.owner);
    await syncAll();
    await syncOnce(o2, shop.owner);
    expect([owner, o2, a, b].map((s) => s.medicine(med)['pack_price']), [6000, 6000, 6000, 6000]);
  });

  test('damaged local stock is rebuilt from the entries', () async {
    a.sell({med: 5});
    await syncOnce(a, shop.staff);
    a.db.execute('update moves set qty = qty * 100');
    await syncOnce(a, shop.staff);
    expect(units(a, med), 995);
  });

  test('owner after staff gets old costs; logout removes everything but not unsent bills', () async {
    await syncOnce(b, shop.owner);
    expect(b.db.select('select * from costs'), isNotEmpty);
    b.sell({med: 5});
    expect(b.wipe, throwsA(isA<StoreError>()));
    await syncOnce(b, shop.owner);
    b.wipe();
    expect(b.db.select('select * from entries'), isEmpty);
    await syncOnce(b, shop.staff);
    expect(units(b, med), 995);
    expect(b.entry(b.sell({med: 1}))['body']['number'], 'C1-0002');
  });

  test('disabled staff cannot sync; owner on that device sends the bills', () async {
    a.sell({med: 5});
    await shop.owner.call('set_member_active', {'p_user': shop.staff.user, 'p_active': false});
    await expectLater(syncOnce(a, shop.staff), throwsA(isA<ServerException>()));
    expect(a.unsynced, 1);
    final code = await shop.owner.call('create_join_code', {'p_name': 'Bilal'});
    final bilal = PgServer(db, const Uuid().v4());
    await bilal.call('join_shop', {'p_code': '$code'});
    await expectLater(syncOnce(a, bilal), throwsA(isA<StoreError>()));
    await syncOnce(a, shop.owner);
    expect(await serverStock(), 995);
  });
}
