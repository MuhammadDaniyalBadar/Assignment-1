import 'dart:math';

import 'khata.dart';
import 'store.dart';
import 'sync.dart';

/// name, company, unit, pack, price per pack, opening packs, limit in packs, distributor, expiry in months
const _catalog = [
  ('Panadol 500mg', 'GSK', 'goli', 200, 76000, 30, 4, 'UDL', 19),
  ('Panadol Extra', 'GSK', 'goli', 100, 52000, 14, 3, 'UDL', 16),
  ('Loprin 75mg', 'Highnoon', 'goli', 30, 8500, 60, 8, 'City Pharma', 10),
  ('Flagyl 400mg', 'Sanofi', 'goli', 20, 10400, 45, 6, 'City Pharma', 5),
  ('Risek 20mg', 'Getz', 'capsule', 14, 39500, 40, 5, 'UDL', 14),
  ('Brufen 400mg', 'Abbott', 'goli', 30, 14800, 40, 5, 'City Pharma', 17),
  ('Augmentin 625mg', 'GSK', 'goli', 6, 28500, 50, 6, 'UDL', 8),
  ('Arinac Forte', 'Abbott', 'goli', 100, 98000, 9, 2, 'City Pharma', 12),
  ('Disprin', 'Reckitt', 'goli', 600, 105000, 5, 1, 'City Pharma', 21),
  ('Ponstan Forte', 'Pfizer', 'goli', 100, 87000, 10, 2, 'UDL', 15),
  ('Surbex Z', 'Abbott', 'goli', 30, 61000, 26, 4, 'City Pharma', 3),
  ('Glucophage 500mg', 'Merck', 'goli', 50, 24500, 36, 5, 'UDL', 18),
  ('Concor 5mg', 'Merck', 'goli', 14, 23200, 34, 5, 'UDL', 1),
  ('Motilium', 'Aspin', 'goli', 50, 48000, 15, 3, 'City Pharma', 11),
  ('Calpol Syrup', 'GSK', 'bottle', 1, 11500, 70, 10, 'UDL', 11),
  ('Hydryllin Syrup', 'Searle', 'bottle', 1, 12400, 44, 12, 'City Pharma', 6),
  ('Gaviscon Syrup', 'Reckitt', 'bottle', 1, 32000, 34, 8, 'City Pharma', 13),
  ('Polyfax Ointment', 'GSK', 'tube', 1, 14200, 40, 8, 'UDL', 2),
  ('ORS Sachet', 'Searle', 'sachet', 20, 50000, 16, 3, 'City Pharma', 20),
  ('Voltral Injection', 'Novartis', 'injection', 5, 41000, 18, 3, 'UDL', 9),
];

const _customers = ['Haji Aslam', 'Rashid Kiryana', 'Bilal Sahib', 'Ustad Nadeem', 'Khala Rukhsana', 'Master Iqbal', 'Imran Tailor', 'Sheikh Waqar'];

/// Fills an empty demo shop with 40 days of work, and later days up to now each time the app opens.
void addSampleData(Store target) {
  var now = target.clock();
  final real = now;
  final s = Store(target.db, clock: () => now)
    ..setMeta('role', 'owner')
    ..setMeta('user_id', 'demo')
    ..setMeta('shop', 'Demo Medical Store')
    ..setMeta('device_code', 'C1');
  // Sample data can be made again, so it need not wait for the disk.
  s.db.execute('pragma synchronous = off');
  DateTime day(int back, [int hour = 11]) => DateTime(real.year, real.month, real.day - back, hour);

  var first = 40;
  final seeded = s.meta('seeded');
  if (seeded == null) {
    now = day(41);
    s.setMeta('user_name', 'Maalik');
    final month = DateTime(real.year, real.month);
    for (final (name, company, unit, pack, price, packs, min, distributor, months) in _catalog) {
      final id = s.saveMedicine(
          name: name, company: company, unit: unit, packSize: pack, packPrice: price, minQty: min * 2 * pack);
      final e = DateTime(month.year, month.month + months);
      s.receive('opening', [
        ReceiveLine(
            medicineId: id, qty: packs * 5 * pack, expiry: ymd(e).substring(0, 7),
            cost: price * packs * 5 * 84 ~/ 100, batchNo: '${name[0]}${1000 + name.hashCode.abs() % 9000}')
      ], distributor: distributor);
    }
    for (final c in _customers) {
      s.saveCustomer(c, '');
    }
    s.record('staff', {'name': 'Hamza', 'salary': 2800000});
    s.record('staff', {'name': 'Bilal', 'salary': 2200000});
    now = day(2);
    s.record('holiday', {'name': 'Quaid-e-Azam Day', 'date': '${real.year}-12-25'});
    for (final (payee, amount, inDays) in [('UDL', 8450000, 2), ('City Pharma', 4120000, 13 - real.weekday), ('UDL', 6200000, 11)]) {
      s.saveCheque(bank: 'UBL', number: '${10045200 + inDays}', payee: payee, amount: amount, date: day(-inDays));
    }
  } else {
    first = min(40, day(0).difference(DateTime.parse('$seeded 11:00:00')).inDays - 1);
  }

  final meds = s.medicines();
  for (var back = first; back >= 0; back--) {
    final rnd = Random(day(back).day * 100 + day(back).month);
    // Today only runs up to the present minute.
    final open = back == 0 ? s.dayStartOf(real) : day(back, 9);
    final minutes = back == 0 ? real.difference(open).inMinutes : 14 * 60;
    if (minutes < 5) continue;
    final bills = 26 + rnd.nextInt(10);
    for (var i = 0; i < bills; i++) {
      now = open.add(Duration(minutes: minutes * (i + 1) ~/ (bills + 1)));
      s.setMeta('user_name', rnd.nextInt(3) == 0 ? 'Bilal' : 'Hamza');
      final items = <String, int>{};
      for (var k = 1 + rnd.nextInt(3); k > 0; k--) {
        final m = meds[rnd.nextInt(meds.length)];
        final pack = m['pack_size'] as int;
        items[m['id'] as String] = pack == 1 ? 1 + rnd.nextInt(2) : pack <= 30 ? pack * (1 + rnd.nextInt(2)) : 10 * (1 + rnd.nextInt(4));
      }
      final udhaar = rnd.nextInt(9) == 0;
      try {
        final id = s.sell(items, udhaar: udhaar, customer: udhaar ? _customers[rnd.nextInt(_customers.length)] : '');
        if (rnd.nextInt(40) == 0) {
          now = now.add(const Duration(minutes: 1));
          s.takeBack(id, [ReturnLine(items.keys.first, 1, damaged: rnd.nextBool())]);
        }
      } on StoreError {
        // Out of stock: this customer leaves without it.
      }
    }
    s.setMeta('user_name', 'Maalik');
    void at(int hour, void Function() f) {
      now = back == 0 ? real.subtract(const Duration(minutes: 1)) : day(back, hour);
      f();
    }

    at(13, () => s.spend('dukaan', 60000 + 10000 * rnd.nextInt(5), 'Chai aur khana'));
    if (back % 3 == 0) {
      final notes = ['Sabzi aur gosht', 'Bachon ki fees', 'Petrol', 'Doodh wala'];
      at(18, () => s.spend('ghar', 150000 + 50000 * rnd.nextInt(8), notes[rnd.nextInt(notes.length)]));
    }
    if (back % 9 == 4) at(20, () => s.spend('dukaan', 850000, 'Bijli ka bill'));
    if (back % 6 == 1) {
      at(21, () => s.spend('advance', 200000, 'Advance', staff: rnd.nextBool() ? 'Hamza' : 'Bilal'));
    }
    // Stops a few days before today, so there is something to order.
    if (back > 6 && back % 4 == 3) {
      at(12, () {
        s.toOrder().forEach((distributor, low) {
          final lines = [
            for (final m in low)
              ReceiveLine(
                  medicineId: m['id'] as String, qty: (m['min_qty'] as int) * 5,
                  expiry: ymd(DateTime(real.year + 2, real.month + rnd.nextInt(6))).substring(0, 7),
                  cost: Store.lineAmount(m, (m['min_qty'] as int) * 5) * 84 ~/ 100, batchNo: 'N${1000 + rnd.nextInt(9000)}')
          ];
          s.receive('purchase', lines, distributor: distributor, billNo: '${20000 + rnd.nextInt(9999)}',
              billTotal: lines.fold(0, (a, l) => a! + l.cost), confirmed: true);
        });
      });
    }
    if (back % 5 == 2) {
      at(19, () {
        final c = s.customers().first, owed = c['balance'] as int;
        if (owed > 100000) s.takePayment(c['name'] as String, owed ~/ 200000 * 100000 + 50000);
      });
    }
  }
  s.setMeta('seeded', ymd(real));
  s.setMeta('user_name', 'Maalik');
  s.db.execute('pragma synchronous = full');
}

/// Demo only: throws everything away and starts the sample shop again.
void resetDemo(Store s) {
  s.db.execute('''delete from moves; delete from batches; delete from costs; delete from medicines;
    delete from entries; delete from meta where key <> 'lang';''');
  addSampleData(s);
}

/// A distributor bill as it looks on paper, for trying the photo screen without AI.
class SampleBill {
  const SampleBill(this.distributor, this.number, this.tax, this.about, this.lines, {this.unsure = -1});
  final String distributor, number, about;
  final BillTax tax;

  /// medicine, packs, amount in paisa, batch
  final List<(String, int, int, String)> lines;

  /// The line the photo left in doubt.
  final int unsure;
  int get sum => lines.fold(0, (a, l) => a + l.$3);
  int get taxAmount => tax == BillTax.below ? halfPercent(sum) : 0;
  int get total => sum + taxAmount;
}

const sampleBills = [
  SampleBill('UDL', 'U-88213', BillTax.included, 'Tax har line mein shamil', [
    ('Panadol 500mg', 10, 641600, 'PN4471'),
    ('Augmentin 625mg', 12, 288725, 'AG1180'),
    ('Risek 20mg', 10, 333450, 'RS0932'),
    ('Calpol Syrup', 24, 232960, 'CL5520'),
  ]),
  SampleBill('City Pharma', 'CP-1409', BillTax.below, 'Tax neeche alag likha', [
    ('Loprin 75mg', 20, 142000, 'LP7731'),
    ('Hydryllin Syrup', 36, 374400, 'HY2204'),
    ('Brufen 400mg', 15, 186000, 'BR6618'),
    ('Surbex Z', 6, 306000, 'SZ0417'),
  ], unsure: 2),
  SampleBill('Kacha bill', '57', BillTax.none, 'Kacha bill, tax nahi likha', [
    ('Flagyl 400mg', 10, 87000, 'FL3390'),
    ('ORS Sachet', 4, 168000, 'OR1125'),
    ('Polyfax Ointment', 12, 142800, 'PX8842'),
  ]),
];

/// A server in memory, for showing two devices on one screen. The rules that matter are the same:
/// one id counts once, and entries go out in the order they came in.
class DemoServer {
  final _log = <Json>[];

  int get stock => _stock().values.fold(0, (a, b) => a + b);

  Map<String, int> _stock() {
    final out = <String, int>{};
    for (final e in _log) {
      for (final m in ((e['body'] as Json)['moves'] ?? const []) as List) {
        final k = '${m['batch_id']}:${m['bucket']}';
        out[k] = (out[k] ?? 0) + (m['qty'] as int);
      }
    }
    return out..removeWhere((_, v) => v == 0);
  }
}

/// One device's line to [DemoServer]; [online] is the switch on the screen.
class DemoLink implements Server {
  DemoLink(this.server, this.name);
  final DemoServer server;
  final String name;
  bool online = true;

  @override
  Future<dynamic> call(String function, [Json args = const {}]) async {
    if (!online) throw Exception('net nahi');
    switch (function) {
      case 'me':
        return {'user_id': name, 'name': name, 'role': 'owner', 'shop': 'Demo', 'shop_id': 'demo'};
      case 'push':
        return [
          for (final e in args['p_entries'] as List)
            () {
              final known = server._log.where((x) => x['id'] == e['id']).firstOrNull;
              if (known != null) return {'id': e['id'], 'seq': known['seq'], 'error': null};
              server._log.add({...e as Json, 'seq': server._log.length + 1});
              return {'id': e['id'], 'seq': server._log.length, 'error': null};
            }()
        ];
      case 'pull':
        return {'entries': server._log.skip(args['p_after'] as int).toList(), 'more': false, 'last': server._log.length};
      default:
        return {'seq': server._log.length, 'stock': server._stock()};
    }
  }
}
