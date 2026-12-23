import 'package:flutter_test/flutter_test.dart';
import 'package:pharmacy/store.dart';

import 'helpers.dart';

Matcher fails(String part) => throwsA(isA<StoreError>().having((e) => e.message, 'message', contains(part)));

void main() {
  final now = DateTime(2026, 12, 23, 15);
  late Store s;
  late String med;
  setUp(() {
    s = ownerStore(null, () => now);
    // Rs 85 for 30: a single goli is not a whole number of paisa.
    med = s.saveMedicine(name: 'Loprin', packSize: 30, packPrice: 8500);
  });
  void open(int qty, String expiry, int cost) =>
      s.receive('opening', [ReceiveLine(medicineId: med, qty: qty, expiry: expiry, cost: cost)]);

  test('sale takes the earliest expiry first and skips expired', () {
    open(10, '2026-11', 100);
    open(50, '2027-05', 100);
    open(5, '2026-12', 100);
    s.sell({med: 8});
    expect(s.batches(med).map((b) => b['ok']), [10, 0, 47]);
    expect(s.stock().single, containsPair('expired', 10));
    expect(() => s.sell({med: 48}), fails('sirf 47 goli'));
    expect(units(s, med), 47, reason: 'a refused bill changes nothing');
    expect(s.bills().length, 1);
  });

  test('returns in steps add up to the bill and never more', () {
    open(3, '2027-01', 100);
    open(100, '2027-05', 100);
    final id = s.sell({med: 7});
    expect(s.entry(id)['body']['total'], 1983);
    var back = 0;
    for (var i = 0; i < 7; i++) {
      back += s.entry(s.takeBack(id, [ReturnLine(med, 1, damaged: i == 6)]))['body']['total'] as int;
    }
    expect(back, 1983);
    expect(units(s, med), 102);
    expect(s.stock().single['damaged'], 1);
    expect(() => s.takeBack(id, [ReturnLine(med, 1)]), fails('zyada wapsi'));
  });

  test('one return asking twice for the same goli is refused', () {
    open(10, '2027-01', 100);
    final id = s.sell({med: 2});
    expect(() => s.takeBack(id, [ReturnLine(med, 2), ReturnLine(med, 1, damaged: true)]), fails('zyada wapsi'));
    expect(units(s, med), 8);
  });

  test('profit uses each batch\'s own cost; damaged return is a loss', () {
    open(30, '2027-01', 3000); // 1 rupee each
    open(30, '2027-05', 6000); // 2 rupees each
    final id = s.sell({med: 60});
    final from = s.dayStart(), to = from.add(const Duration(days: 1));
    expect(s.summary(from, to), containsPair('profit', 17000 - 9000));
    s.takeBack(id, [ReturnLine(med, 30, damaged: true)]);
    expect(s.summary(from, to), containsPair('profit', 8500 - 9000));
    s.takeBack(id, [ReturnLine(med, 30)]);
    expect(s.summary(from, to), containsPair('profit', 0 - 3000));
    expect(s.summary(from, to), containsPair('sale', 0));
  });

  test('purchase must match its total and asks about an unusual quantity', () {
    ReceiveLine l(int q) => ReceiveLine(medicineId: med, qty: q, expiry: '2027-05', cost: 500);
    expect(() => s.receive('purchase', [l(10)], billTotal: 501), fails('jor Rs 5 hai'));
    s.receive('purchase', [l(1000)], billTotal: 500);
    expect(() => s.receive('purchase', [l(100000)], billTotal: 500),
        throwsA(isA<StoreError>().having((e) => e.canConfirm, 'canConfirm', true)));
    expect(units(s, med), 1000);
    s.receive('purchase', [l(3000)], billTotal: 500);
    expect(units(s, med), 4000);
  });

  test('count stores the difference; staff cannot count or buy', () {
    open(10, '2027-05', 100);
    final b = s.batches(med).single['id'] as String;
    s.count(b, 7, 'ginti');
    expect(units(s, med), 7);
    s.setMeta('role', 'staff');
    expect(() => s.count(b, 9, 'x'), fails('sirf maalik'));
    expect(() => open(1, '2027-05', 1), fails('sirf maalik'));
    expect(() => s.summary(now, now), fails('sirf maalik'));
  });

  test('udhaar needs a name; money parsing and printing', () {
    open(10, '2027-05', 100);
    expect(() => s.sell({med: 1}, udhaar: true), fails('customer ka naam'));
    expect(parsePaisa('1,234.5'), 123450);
    expect(parsePaisa('0.29'), 29);
    expect(parsePaisa('1.234'), null);
    expect(parsePaisa('-5'), null);
    expect(rupees(123450), 'Rs 1,234.50');
    expect(rupees(-100000000), '-Rs 1,000,000');
  });
}
