import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/demo.dart';
import 'package:pharmacy/khata.dart';
import 'package:pharmacy/store.dart';
import 'package:pharmacy/sync.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

void main() {
  var now = DateTime(2026, 12, 23, 15);
  late Store s;
  setUp(() {
    now = DateTime(2026, 12, 23, 15);
    s = ownerStore(null, () => now)..setMeta('shop', 'Test');
  });

  test('tax parts add up to the tax', () {
    for (final lines in [[1, 1, 1], [333, 333, 334], [0, 5], [142000, 374400, 186001]]) {
      final sum = lines.fold(0, (a, b) => a + b), tax = halfPercent(sum);
      final out = spreadTax(lines, tax);
      expect(out.fold(0, (a, b) => a + b), sum + tax);
      for (final (i, l) in lines.indexed) {
        expect(out[i], greaterThanOrEqualTo(l));
      }
    }
    expect(halfPercent(900000), 4500);
    for (final b in sampleBills) {
      expect(spreadTax([for (final l in b.lines) l.$3], b.taxAmount).fold(0, (a, c) => a + c), b.total);
    }
  });

  test('check on Saturday clears Monday; alerts Friday 11 AM and that midnight; holidays move both', () {
    var t = chequeTimes(DateTime(2027, 1, 2), {});
    expect(t['clearing'], DateTime(2027, 1, 4));
    expect(t['alert_night'], DateTime(2027, 1, 4));
    expect(t['alert_bank'], DateTime(2027, 1, 1, 11));
    t = chequeTimes(DateTime(2027, 1, 3), {'2027-01-04', '2027-01-01'});
    expect(t['clearing'], DateTime(2027, 1, 5));
    expect(t['alert_bank'], DateTime(2026, 12, 31, 11));
    t = chequeTimes(DateTime(2026, 12, 23), {});
    expect([t['clearing'], t['alert_bank']], [DateTime(2026, 12, 23), DateTime(2026, 12, 22, 11)]);
  });

  test('udhaar: bill, wapsi and payment make the balance; naqd does not', () {
    final med = s.saveMedicine(name: 'A', packSize: 1, packPrice: 10000);
    s.receive('opening', [ReceiveLine(medicineId: med, qty: 50, expiry: '2028-01', cost: 1)]);
    now = DateTime(2026, 11, 20);
    s.sell({med: 2}, udhaar: true, customer: 'Aslam');
    now = DateTime(2026, 12, 5);
    final id = s.sell({med: 3}, udhaar: true, customer: ' aslam ');
    s.sell({med: 9}, customer: 'Aslam');
    s.takeBack(id, [ReturnLine(med, 1)]);
    s.takePayment('Aslam', 15000);
    final c = s.customers().single;
    expect(c['balance'], 25000);
    expect(s.ledger('ASLAM').map((r) => r['balance']), [20000, 50000, 40000, 25000]);
    expect(s.monthMessage(c), allOf(contains('Pichla baqaya: Rs 200'), contains('dawai: Rs 300'), contains('diye: Rs 250')));
  });

  test('salary less advance, ghar apart from dukaan', () {
    s.record('staff', {'name': 'Hamza', 'salary': 2800000});
    now = DateTime(2026, 11, 30);
    s.spend('advance', 100000, '', staff: 'Hamza');
    now = DateTime(2026, 12, 23, 15);
    s.spend('advance', 300000, '', staff: 'Hamza');
    s.spend('ghar', 500000, 'Fees');
    s.spend('dukaan', 70000, 'Chai');
    expect(s.staffAccounts().single, containsPair('left', 2500000));
    expect(s.daySummary(s.dayStart()), allOf(containsPair('kharcha', 70000), containsPair('bachat', -70000)));
    s.setMeta('role', 'staff');
    expect(() => s.spend('ghar', 1, 'x'), throwsA(isA<StoreError>()));
  });

  test('orders and expiry', () {
    final med = s.saveMedicine(name: 'A', packSize: 10, packPrice: 1000, minQty: 20);
    ReceiveLine l(int q, String e) => ReceiveLine(medicineId: med, qty: q, expiry: e, cost: 100);
    s.receive('opening', [l(15, '2027-06'), l(3, '2026-11'), l(9, '2027-07')], distributor: 'UDL');
    s.count(s.batches(med).last['id'] as String, 0, 'x');
    expect(s.toOrder()['UDL']!.single['packs'], 5);
    expect(s.expiring().map((b) => b['left']), [-1, 6]);
  });

  test('WhatsApp numbers', () {
    expect(whatsapp('0300-1234567', 'a b&c').toString(), 'https://wa.me/923001234567?text=a%20b%26c');
    expect(whatsapp('+92 300 1234567', '').path, '/923001234567');
    expect(whatsapp('', 'x').path, '/');
  });

  test('sample shop is sound, tops up on later days and never oversells', () {
    final d = Store(sqlite3.openInMemory(), clock: () => now);
    final w = Stopwatch()..start();
    addSampleData(d);
    printOnFailure('${w.elapsedMilliseconds} ms');
    expect(d.alerts(), isEmpty);
    final today = d.daySummary(d.dayStart());
    expect(today['bills'], greaterThan(5));
    expect(today['profit'], greaterThan(0));
    expect(d.toOrder(), isNotEmpty);
    expect(d.expiring(), isNotEmpty);
    final n = d.bills(limit: 9999).length;
    addSampleData(d);
    expect(d.bills(limit: 9999).length, n);
    now = DateTime(2026, 12, 26, 20);
    addSampleData(d);
    expect(d.daySummary(d.dayStart())['bills'], greaterThan(5));
    expect(d.stock().every((m) => (m['ok'] as int) >= 0), true);
  });

  test('two devices on the demo server', () async {
    final server = DemoServer();
    final links = [DemoLink(server, 'A'), DemoLink(server, 'B')];
    final d = [ownerStore(), ownerStore()];
    final med = d[0].saveMedicine(name: 'P', packSize: 10, packPrice: 1000);
    d[0].receive('opening', [ReceiveLine(medicineId: med, qty: 100, expiry: '2099-01', cost: 1)]);
    await syncOnce(d[0], links[0]);
    await syncOnce(d[1], links[1]);
    links[0].online = false;
    d[0].sell({med: 5});
    d[1].sell({med: 3});
    await syncOnce(d[1], links[1]);
    await expectLater(syncOnce(d[0], links[0]), throwsException);
    expect(server.stock, 97);
    links[0].online = true;
    await syncOnce(d[0], links[0]);
    await syncOnce(d[1], links[1]);
    expect([units(d[0], med), units(d[1], med), server.stock], [92, 92, 92]);
  });
}
