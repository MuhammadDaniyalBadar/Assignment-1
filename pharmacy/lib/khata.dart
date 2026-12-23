import 'lang.dart';
import 'store.dart';

/// The owner's books: udhaar, checks, kharcha, orders and expiry. No stock is changed here.
extension Khata on Store {
  // ---- udhaar (shortcut: a customer is known by name; two people with one name share a khata, add ids in stage 3)

  void saveCustomer(String name, String phone) {
    if (name.trim().isEmpty) throw StoreError(tr('Customer ka naam likhein'));
    record('customer', {'name': name.trim(), 'phone': phone.trim()});
  }

  List<Json> _udhaarRows() => [
        for (final r in db.select('''
          select id, kind, json_extract(body, '\$.at') at, json_extract(body, '\$.customer') customer,
            json_extract(body, '\$.number') number, json_extract(body, '\$.total') total
          from entries where kind = 'payment'
            or (kind in ('sale', 'return') and json_extract(body, '\$.payment') = 'udhaar')
          order by at, n'''))
          {...r, 'amount': r['kind'] == 'sale' ? r['total'] : -(r['total'] as int)}
      ];

  /// `name`, `phone`, `balance` and `last`, the largest balance first.
  List<Json> customers() {
    final all = <String, Json>{};
    Json of(String name) => all.putIfAbsent(
        name.trim().toLowerCase(), () => {'name': name.trim(), 'phone': '', 'balance': 0, 'last': ''});
    for (final c in records('customer')) {
      of(c['name'] as String)['phone'] = c['phone'];
    }
    for (final r in _udhaarRows()) {
      final c = of(r['customer'] as String);
      c['balance'] = (c['balance'] as int) + (r['amount'] as int);
      c['last'] = r['at'];
    }
    return all.values.toList()..sort((a, b) => (b['balance'] as int).compareTo(a['balance'] as int));
  }

  /// One customer's rows with the running `balance`, oldest first.
  List<Json> ledger(String name) {
    var balance = 0;
    return [
      for (final r in _udhaarRows())
        if ((r['customer'] as String).trim().toLowerCase() == name.trim().toLowerCase())
          {...r, 'balance': balance += r['amount'] as int}
    ];
  }

  void takePayment(String customer, int amount) {
    if (amount < 1) throw StoreError(tr('Raqam likhein'));
    record('payment', {'customer': customer, 'total': amount});
  }

  String monthMessage(Json customer) {
    final now = clock(), rows = ledger(customer['name'] as String);
    final from = DateTime(now.year, now.month).toUtc().toIso8601String();
    var before = 0, bills = 0, paid = 0;
    for (final r in rows) {
      final a = r['amount'] as int;
      if ((r['at'] as String).compareTo(from) < 0) {
        before += a;
      } else if (a > 0) {
        bills += a;
      } else {
        paid -= a;
      }
    }
    return tr('Assalam o alaikum {0},\n{1} ka khata:\n\nPichla baqaya: {2}\nIs mahine ki dawai: {3}\nAap ne diye: {4}\n*Kul baqaya: {5}*\n\nShukriya, {6}', [customer['name'], monthName(now), rupees(before), rupees(bills), rupees(paid), rupees(customer['balance'] as int), tr(meta('shop') ?? '')]);
  }

  // ---- checks

  void saveCheque({required String bank, required String number, required String payee, required int amount, required DateTime date}) {
    if (payee.trim().isEmpty) throw StoreError(tr('Kis ko diya, wo naam likhein'));
    if (amount < 1) throw StoreError(tr('Raqam likhein'));
    record('cheque', {
      'bank': bank, 'number': number.trim(), 'payee': payee.trim(), 'amount': amount, 'date': ymd(date),
    });
  }

  Map<String, String> holidays() =>
      {for (final h in records('holiday')) h['date'] as String: h['name'] as String};

  /// Checks still to clear, the nearest first, with the `clearing` day and both alert times.
  List<Json> cheques() {
    final done = {for (final c in records('cheque_done')) c['ref']};
    final off = holidays().keys.toSet();
    return [
      for (final c in records('cheque'))
        if (!done.contains(c['entry'])) {...c, ...chequeTimes(DateTime.parse(c['date'] as String), off)}
    ]..sort((a, b) => (a['clearing'] as DateTime).compareTo(b['clearing'] as DateTime));
  }

  // ---- kharcha: type is `dukaan`, `ghar`, `advance` or `salary`

  void spend(String type, int amount, String note, {String staff = ''}) {
    if (amount < 1) throw StoreError(tr('Raqam likhein'));
    if (type == 'dukaan' || type == 'ghar') {
      if (note.trim().isEmpty) throw StoreError(tr('Kis cheez ka kharcha, wo likhein'));
    } else if (staff.isEmpty) {
      throw StoreError(tr('Larka chunein'));
    }
    record('expense', {'type': type, 'amount': amount, 'note': note.trim(), 'staff': staff});
  }

  List<Json> expenses(DateTime from, DateTime to, [String? type]) => [
        for (final e in records('expense').reversed)
          if (type == null || e['type'] == type)
            if (!DateTime.parse(e['at'] as String).isBefore(from) && DateTime.parse(e['at'] as String).isBefore(to)) e
      ];

  int spent(DateTime from, DateTime to, String type) =>
      expenses(from, to, type).fold(0, (a, e) => a + (e['amount'] as int));

  (DateTime, DateTime) month() {
    final n = clock();
    return (DateTime(n.year, n.month), DateTime(n.year, n.month + 1));
  }

  /// Each larka with `salary`, `advance` this month, what is `left`, and whether it was `paid`.
  List<Json> staffAccounts() {
    final (from, to) = month();
    final salary = <String, int>{for (final s in records('staff')) s['name'] as String: s['salary'] as int};
    final rows = expenses(from, to);
    return [
      for (final MapEntry(key: name, value: pay) in salary.entries)
        () {
          final advance = rows
              .where((e) => e['type'] == 'advance' && e['staff'] == name)
              .fold(0, (a, e) => a + (e['amount'] as int));
          return {
            'name': name, 'salary': pay, 'advance': advance, 'left': pay - advance,
            'paid': rows.any((e) => e['type'] == 'salary' && e['staff'] == name),
          };
        }()
    ];
  }

  // ---- stock to order, and stock about to expire

  String distributorOf(String medicineId) {
    final r = db.select('''select b.distributor d from batches b join moves v on v.batch_id = b.id
      where b.medicine_id = ? and b.distributor <> '' order by v.at desc limit 1''', [medicineId]);
    return r.isEmpty ? tr('Distributor') : r.first['d'] as String;
  }

  /// Medicines at or under their limit, by distributor. `packs` fills up to three times the limit.
  Map<String, List<Json>> toOrder() {
    final out = <String, List<Json>>{};
    for (final m in stock()) {
      final min = m['min_qty'] as int, ok = m['ok'] as int, pack = m['pack_size'] as int;
      if (min == 0 || ok > min) continue;
      out
          .putIfAbsent(distributorOf(m['id'] as String), () => [])
          .add({...m, 'packs': (min * 3 - ok + pack - 1) ~/ pack});
    }
    return out;
  }

  String orderMessage(String distributor, List<Json> lines) => tr('Assalam o alaikum {0},\n{1} ka order:\n\n{2}\n\nShukriya', [distributor, tr(meta('shop') ?? ''), [for (final (i, l) in lines.indexed) '${i + 1}. ${l['name']}: ${l['packs']} ${unitName(l['pack_size'] == 1 ? l['unit'] : 'dabba', l['packs'] as int)}'].join('\n')]);

  /// Sellable batches that expire within [months], the nearest first. `left` is in months, negative when expired.
  List<Json> expiring([int months = 6]) {
    final now = clock();
    return [
      for (final r in db.select('''
        select b.*, m.name, m.unit, m.pack_size, sum(v.qty) ok, c.qty cost_qty, c.total cost_total
        from batches b join medicines m on m.id = b.medicine_id join moves v on v.batch_id = b.id and v.bucket = 'ok'
        left join costs c on c.batch_id = b.id group by b.id having ok > 0 order by b.expiry, m.name'''))
        {
          ...r,
          'left': _monthsTo(now, r['expiry'] as String),
          'value': r['cost_qty'] == null ? 0 : (r['ok'] as int) * (r['cost_total'] as int) ~/ (r['cost_qty'] as int),
        }
    ].where((b) => (b['left'] as int) <= months).toList();
  }

  static int _monthsTo(DateTime now, String expiry) =>
      int.parse(expiry.substring(0, 4)) * 12 + int.parse(expiry.substring(5)) - now.year * 12 - now.month;

  String expiryMessage(String distributor, List<Json> batches) => tr('Assalam o alaikum {0},\nYe dawaiyan 6 mahine mein expire ho rahi hain. Wapsi ya tabdeeli bata dein:\n\n{1}\n\nShukriya, {2}', [distributor, [
        for (final (i, b) in batches.indexed)
          tr('{0}. {1}, batch {2}, expiry {3}, {4} {5}', [i + 1, b['name'], b['batch_no'], b['expiry'], b['ok'], unitName(b['unit'], b['ok'] as int)])
      ].join('\n'), tr(meta('shop') ?? '')]);

  // ---- raat ki summary

  Json daySummary(DateTime from) {
    final to = DateTime(from.year, from.month, from.day + 1, from.hour);
    final s = summary(from, to), kharcha = spent(from, to, 'dukaan');
    final received = records('payment')
        .where((p) => !DateTime.parse(p['at'] as String).isBefore(from) && DateTime.parse(p['at'] as String).isBefore(to))
        .fold(0, (a, p) => a + (p['total'] as int));
    return {...s, 'kharcha': kharcha, 'bachat': (s['profit'] as int) - kharcha, 'received': received};
  }

  String summaryMessage(DateTime from) {
    final s = daySummary(from), next = DateTime(from.year, from.month, from.day + 1);
    final due = cheques().where((c) => ymd(c['clearing'] as DateTime) == ymd(next)).toList();
    final low = toOrder().values.fold(0, (a, l) => a + l.length);
    return tr('*{0}: {1} {2}*\n\nSale: {3} ({4} bill)\nNaqd: {5}\nUdhaar: {6}\nUdhaar wapas mila: {7}\n\nMunafa: {8}\nDukaan ka kharcha: {9}\n*Bachat: {10}*\n\n{11}\nKam stock: {12} dawaiyan', [tr(meta('shop') ?? ''), dayName(from), dayMonth(from), rupees(s['sale'] as int), s['bills'], rupees(s['naqd'] as int), rupees(s['udhaar'] as int), rupees(s['received'] as int), rupees(s['profit'] as int), rupees(s['kharcha'] as int), rupees(s['bachat'] as int), due.isEmpty ? tr('Kal koi check nahi.') : tr('Kal check: {0}', [due.map((c) => '${c['payee']} ${rupees(c['amount'] as int)}').join(', ')]), low]);
  }
}

/// The three kinds of distributor bill.
enum BillTax { included, below, none }

/// Adds [tax] to the lines in proportion; the parts always add up to exactly [tax].
List<int> spreadTax(List<int> lines, int tax) {
  final sum = lines.fold(0, (a, b) => a + b);
  if (sum == 0) return lines;
  var run = 0;
  return [
    for (final l in lines) l - tax * run ~/ sum + tax * (run += l) ~/ sum,
  ];
}

/// 0.5%, rounded to the nearest paisa.
int halfPercent(int amount) => (amount * 5 + 500) ~/ 1000;

/// A check for a closed day clears on the next open one. Alerts come at 12 that night
/// and at 11 AM on the working day before, while the bank is still open.
Json chequeTimes(DateTime date, Set<String> holidays) {
  bool closed(DateTime d) => d.weekday > 5 || holidays.contains(ymd(d));
  var day = DateTime(date.year, date.month, date.day);
  while (closed(day)) {
    day = DateTime(day.year, day.month, day.day + 1);
  }
  var before = DateTime(day.year, day.month, day.day - 1);
  while (closed(before)) {
    before = DateTime(before.year, before.month, before.day - 1);
  }
  return {'clearing': day, 'alert_bank': before.add(const Duration(hours: 11)), 'alert_night': day};
}

/// A wa.me link. Without a usable number WhatsApp asks whom to send it to.
Uri whatsapp(String phone, String text) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('0')) d = '92${d.substring(1)}';
  if (d.length < 11) d = '';
  return Uri.parse('https://wa.me/$d?text=${Uri.encodeComponent(text)}');
}

String _two(int n) => '$n'.padLeft(2, '0');
String ymd(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

const _months = {
  'en': ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
  'ur': ['جنوری', 'فروری', 'مارچ', 'اپریل', 'مئی', 'جون', 'جولائی', 'اگست', 'ستمبر', 'اکتوبر', 'نومبر', 'دسمبر'],
};
const _days = {
  'en': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
  'roman': ['Peer', 'Mangal', 'Budh', 'Jumerat', 'Jumma', 'Hafta', 'Itwaar'],
  'ur': ['پیر', 'منگل', 'بدھ', 'جمعرات', 'جمعہ', 'ہفتہ', 'اتوار'],
};
const _short = {
  'en': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  'roman': ['Peer', 'Man', 'Budh', 'Jmrt', 'Jma', 'Hft', 'Itw'],
};
String _month(DateTime d) => (_months[lang] ?? _months['en']!)[d.month - 1];
String monthName(DateTime d) => '${_month(d)} ${d.year}';
String dayShort(DateTime d) => (_short[lang] ?? _days[lang]!)[d.weekday - 1];
String dayName(DateTime d) => _days[lang]![d.weekday - 1];
String dayMonth(DateTime d) => '${d.day} ${lang == 'ur' ? _month(d) : _month(d).substring(0, 3)}';
