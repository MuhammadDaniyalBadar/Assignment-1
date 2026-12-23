import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'lang.dart';

typedef Json = Map<String, dynamic>;

/// A rule was broken; [message] is shown to the person as it is.
class StoreError implements Exception {
  StoreError(this.message, {this.canConfirm = false});
  final String message;

  /// The same call with `confirmed: true` goes through.
  final bool canConfirm;
  @override
  String toString() => message;
}

class ReceiveLine {
  ReceiveLine({
    required this.medicineId,
    required this.qty,
    required this.expiry,
    required this.cost,
    this.batchNo = '',
  });
  final String medicineId;
  final int qty;

  /// `yyyy-MM`; good to the end of that month.
  final String expiry;

  /// What the whole line cost, in paisa, tax included.
  final int cost;
  final String batchNo;
}

class ReturnLine {
  ReturnLine(this.medicineId, this.qty, {this.damaged = false});
  final String medicineId;
  final int qty;
  final bool damaged;
}

/// One device's copy of the shop. Stock is never stored as a number: it is
/// the sum of `moves`, and a move is only ever added together with its entry.
class Store {
  Store(this.db, {DateTime Function()? clock}) : clock = clock ?? DateTime.now {
    db.execute('''
      pragma journal_mode = wal;
      pragma synchronous = full;
      pragma secure_delete = on;
      pragma busy_timeout = 5000;
      create table if not exists meta (key text primary key, value text) without rowid;
      create table if not exists entries (
        n integer primary key autoincrement,
        id text not null unique,
        seq integer,
        kind text not null,
        body text not null,
        error text
      );
      create index if not exists entries_unsynced on entries (n) where seq is null;
      create index if not exists entries_ref on entries (kind, json_extract(body, '\$.ref'));
      create index if not exists entries_at on entries (kind, json_extract(body, '\$.at'));
      create table if not exists medicines (
        id text primary key, name text not null, company text not null, unit text not null,
        pack_size integer not null, pack_price integer not null, min_qty integer not null
      );
      create table if not exists batches (
        id text primary key, medicine_id text not null, batch_no text not null,
        expiry text not null, distributor text not null
      );
      create table if not exists costs (batch_id text primary key, qty integer not null, total integer not null);
      create table if not exists moves (
        entry_id text not null, idx integer not null, kind text not null, at text not null,
        medicine_id text not null, batch_id text not null, bucket text not null,
        qty integer not null, amount integer not null,
        primary key (entry_id, idx)
      ) without rowid;
      create index if not exists moves_batch on moves (batch_id, bucket, qty);
      create index if not exists moves_at on moves (at);
    ''');
  }

  factory Store.open(String path) => Store(sqlite3.open(path));

  final Database db;
  final DateTime Function() clock;
  static const _uuid = Uuid();

  // ---- plumbing

  T _tx<T>(T Function() body) {
    db.execute('begin immediate');
    try {
      final r = body();
      db.execute('commit');
      return r;
    } catch (_) {
      if (!db.autocommit) db.execute('rollback');
      rethrow;
    }
  }

  String? meta(String key) {
    final r = db.select('select value from meta where key = ?', [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  void setMeta(String key, String? value) => value == null
      ? db.execute('delete from meta where key = ?', [key])
      : db.execute('insert or replace into meta values (?, ?)', [key, value]);

  bool get isOwner => meta('role') == 'owner';
  int get cursor => int.parse(meta('cursor') ?? '0');

  void _ownerOnly() {
    if (!isOwner) throw StoreError(tr('Ye kaam sirf maalik kar sakta hai'));
  }

  String _now() => clock().toUtc().toIso8601String();

  Json _signed(Json body) => {
        'at': _now(),
        'author': meta('user_id'),
        'author_name': meta('user_name'),
        ...body,
      };

  String _append(String kind, Json body) {
    final id = _uuid.v4();
    db.execute('insert into entries (id, kind, body) values (?, ?, ?)', [id, kind, jsonEncode(body)]);
    _apply(id, kind, body);
    return id;
  }

  void _apply(String id, String kind, Json b) {
    switch (kind) {
      case 'medicine':
        db.execute('insert or replace into medicines values (?, ?, ?, ?, ?, ?, ?)',
            [b['id'], b['name'], b['company'], b['unit'], b['pack_size'], b['pack_price'], b['min_qty'] ?? 0]);
      case 'cost':
        for (final c in b['batches'] as List) {
          db.execute('insert or replace into costs values (?, ?, ?)', [c['batch_id'], c['qty'], c['total']]);
        }
      case 'opening' || 'purchase' || 'sale' || 'return' || 'adjust':
        for (final x in (b['batches'] ?? const []) as List) {
          db.execute('insert into batches values (?, ?, ?, ?, ?)',
              [x['id'], x['medicine_id'], x['batch_no'], x['expiry'], b['distributor'] ?? '']);
        }
        final moves = b['moves'] as List;
        for (var i = 0; i < moves.length; i++) {
          final m = moves[i];
          db.execute('insert into moves values (?, ?, ?, ?, ?, ?, ?, ?, ?)', [
            id, i, kind, b['at'], m['medicine_id'], m['batch_id'], m['bucket'], m['qty'], m['amount'] ?? 0,
          ]);
        }
    }
  }

  String _nextNumber(String prefix) {
    final key = 'next_$prefix';
    final n = int.parse(meta(key) ?? '1');
    setMeta(key, '${n + 1}');
    return '${meta('device_code') ?? 'D1'}-$prefix${n.toString().padLeft(4, '0')}';
  }

  // ---- medicines

  List<Json> medicines() =>
      [for (final r in db.select('select * from medicines order by name collate nocase')) Json.of(r)];

  Json medicine(String id) {
    final r = db.select('select * from medicines where id = ?', [id]);
    if (r.isEmpty) throw StoreError(tr('Dawa nahi mili'));
    return Json.of(r.first);
  }

  String saveMedicine({
    String? id,
    required String name,
    String company = '',
    String unit = 'goli',
    required int packSize,
    required int packPrice,
    int minQty = 0,
  }) {
    _ownerOnly();
    if (name.trim().isEmpty) throw StoreError(tr('Dawa ka naam likhein'));
    if (packSize < 1) throw StoreError(tr('Dabbe mein kam se kam 1 hona chahiye'));
    if (packPrice < 1) throw StoreError(tr('Dabbe ki qeemat likhein'));
    final medId = id ?? _uuid.v4();
    _tx(() => _append('medicine', _signed({
          'id': medId, 'name': name.trim(), 'company': company.trim(), 'unit': unit,
          'pack_size': packSize, 'pack_price': packPrice, 'min_qty': minQty,
        })));
    return medId;
  }

  /// Every medicine with `ok` (sellable), `expired` and `damaged` units.
  List<Json> stock() => [
        for (final r in db.select('''
          select m.*,
            coalesce(sum(case when v.bucket = 'ok' and b.expiry >= ?1 then v.qty end), 0) ok,
            coalesce(sum(case when v.bucket = 'ok' and b.expiry < ?1 then v.qty end), 0) expired,
            coalesce(sum(case when v.bucket = 'damaged' then v.qty end), 0) damaged
          from medicines m left join batches b on b.medicine_id = m.id left join moves v on v.batch_id = b.id
          group by m.id order by m.name collate nocase''', [_month()]))
          Json.of(r)
      ];

  /// Batches of a medicine, the one to sell first on top.
  List<Json> batches(String medicineId) => [
        for (final r in db.select('''
          select b.*, coalesce(sum(case when v.bucket = 'ok' then v.qty end), 0) ok,
            coalesce(sum(case when v.bucket = 'damaged' then v.qty end), 0) damaged
          from batches b left join moves v on v.batch_id = b.id
          where b.medicine_id = ? group by b.id order by b.expiry, b.id''', [medicineId]))
          Json.of(r)
      ];

  String _month() => clock().toIso8601String().substring(0, 7);

  // ---- stock coming in

  /// [kind] is `opening` or `purchase`. [billTotal] must match the lines.
  String receive(String kind, List<ReceiveLine> lines,
      {String distributor = '', String billNo = '', int? billTotal, bool confirmed = false}) {
    _ownerOnly();
    if (lines.isEmpty) throw StoreError(tr('Koi dawa nahi likhi'));
    final sum = lines.fold(0, (a, l) => a + l.cost);
    if (kind == 'purchase' && billTotal != sum) {
      throw StoreError(tr('Lines ka jor {0} hai, bill par {1} likha hai', [rupees(sum), rupees(billTotal ?? 0)]));
    }
    for (final l in lines) {
      final m = medicine(l.medicineId);
      if (l.qty < 1) throw StoreError(tr('{0}: tadaad likhein', [m['name']]));
      if (l.cost < 0) throw StoreError(tr('{0}: qeemat ghalat hai', [m['name']]));
      if (!RegExp(r'^20\d\d-(0[1-9]|1[0-2])$').hasMatch(l.expiry)) {
        throw StoreError(tr('{0}: expiry ghalat hai', [m['name']]));
      }
      if (kind == 'purchase' && !confirmed) _checkUnusual(m, l.qty);
    }
    return _tx(() {
      final ids = [for (final _ in lines) _uuid.v4()];
      final id = _append(kind, _signed({
        'distributor': distributor,
        'bill_no': billNo,
        'batches': [
          for (final (i, l) in lines.indexed)
            {'id': ids[i], 'medicine_id': l.medicineId, 'batch_no': l.batchNo, 'expiry': l.expiry}
        ],
        'moves': [
          for (final (i, l) in lines.indexed)
            {'batch_id': ids[i], 'medicine_id': l.medicineId, 'bucket': 'ok', 'qty': l.qty}
        ],
      }));
      // Separate, because staff devices get the stock but never this.
      _append('cost', _signed({
        'ref': id,
        'batches': [
          for (final (i, l) in lines.indexed) {'batch_id': ids[i], 'qty': l.qty, 'total': l.cost}
        ],
      }));
      return id;
    });
  }

  void _checkUnusual(Json m, int qty) {
    final most = db.select('''select max(qty) q from moves
      where medicine_id = ? and kind in ('opening', 'purchase')''', [m['id']]).first['q'] as int?;
    if (most != null && qty > most * 3) {
      throw StoreError(
          tr('{0}: {1} {2} likha hai, pehle zyada se zyada {3} aaya tha. Kya ye sahi hai?', [m['name'], qty, unitName(m['unit'], qty), most]),
          canConfirm: true);
    }
  }

  /// Sets a batch to what was counted by hand. Stores the difference.
  void count(String batchId, int counted, String reason, {bool confirmed = false}) {
    _ownerOnly();
    if (counted < 0) throw StoreError(tr('Ginti ghalat hai'));
    if (reason.trim().isEmpty) throw StoreError(tr('Wajah likhein'));
    final med = db.select('select medicine_id from batches where id = ?', [batchId]).first['medicine_id'] as String;
    if (!confirmed) _checkUnusual(medicine(med), counted);
    _tx(() {
      final diff = counted - _batchQty(batchId, 'ok');
      if (diff == 0) return;
      _append('adjust', _signed({
        'reason': reason.trim(),
        'moves': [
          {'batch_id': batchId, 'medicine_id': med, 'bucket': 'ok', 'qty': diff}
        ],
      }));
    });
  }

  int _batchQty(String id, String bucket) => db.select(
      'select coalesce(sum(qty), 0) q from moves where batch_id = ? and bucket = ?', [id, bucket]).first['q'] as int;

  // ---- sale and return

  static int lineAmount(Json m, int qty) {
    final pack = m['pack_size'] as int;
    return ((m['pack_price'] as int) * qty + pack ~/ 2) ~/ pack;
  }

  /// Returns the entry id, and only after the bill is on disk.
  /// [items] is medicine id to units.
  String sell(Map<String, int> items, {bool udhaar = false, String customer = ''}) {
    if (items.isEmpty) throw StoreError(tr('Bill khali hai'));
    if (udhaar && customer.trim().isEmpty) throw StoreError(tr('Udhaar ke liye customer ka naam likhein'));
    return _tx(() {
      final moves = <Json>[];
      var total = 0;
      items.forEach((medId, qty) {
        final m = medicine(medId);
        if (qty < 1) throw StoreError(tr('{0}: tadaad likhein', [m['name']]));
        final amount = lineAmount(m, qty);
        total += amount;
        var done = 0;
        for (final b in batches(medId)) {
          if (done == qty) break;
          final have = b['ok'] as int;
          if (have <= 0 || (b['expiry'] as String).compareTo(_month()) < 0) continue;
          final take = have < qty - done ? have : qty - done;
          moves.add({
            'batch_id': b['id'], 'medicine_id': medId, 'bucket': 'ok', 'qty': -take,
            'amount': _share(amount, qty, done, take),
          });
          done += take;
        }
        if (done < qty) throw StoreError(tr('{0}: stock mein sirf {1} {2} hai', [m['name'], done, unitName(m['unit'], done)]));
      });
      final id = _append('sale', _signed({
        'number': _nextNumber(''),
        'payment': udhaar ? 'udhaar' : 'naqd',
        'customer': customer.trim(),
        'total': total,
        'moves': moves,
      }));
      setMeta('draft', null);
      return id;
    });
  }

  /// Part of [amount] for [take] units after the first [done]. All parts add up to [amount].
  static int _share(int amount, int qty, int done, int take) =>
      amount * (done + take) ~/ qty - amount * done ~/ qty;

  /// What is on a bill and how much of it can still come back.
  List<Json> billLines(String saleId) => [
        for (final r in db.select('''
          select v.medicine_id, m.name, m.unit, m.pack_size, -sum(v.qty) sold, sum(v.amount) amount,
            coalesce((select sum(r.qty) from moves r join entries e on e.id = r.entry_id
              where e.kind = 'return' and json_extract(e.body, '\$.ref') = ?1
                and r.medicine_id = v.medicine_id), 0) returned
          from moves v join medicines m on m.id = v.medicine_id
          where v.entry_id = ?1 group by v.medicine_id order by min(v.idx)''', [saleId]))
          Json.of(r)
      ];

  String takeBack(String saleId, List<ReturnLine> lines) {
    if (lines.isEmpty) throw StoreError(tr('Wapsi ki dawa chunein'));
    return _tx(() {
      final sale = entry(saleId);
      final returned = <String, int>{
        for (final r in db.select('''
          select r.batch_id, sum(r.qty) q from moves r join entries e on e.id = r.entry_id
          where e.kind = 'return' and json_extract(e.body, '\$.ref') = ? group by r.batch_id''', [saleId]))
          r['batch_id'] as String: r['q'] as int
      };
      final moves = <Json>[];
      var total = 0;
      for (final l in lines) {
        if (l.qty < 1) throw StoreError(tr('Wapsi ki tadaad likhein'));
        var left = l.qty;
        for (final m in sale['body']['moves'] as List) {
          if (left == 0) break;
          if (m['medicine_id'] != l.medicineId) continue;
          final batch = m['batch_id'] as String;
          final sold = -(m['qty'] as int);
          final back = returned[batch] ?? 0;
          final take = sold - back < left ? sold - back : left;
          if (take <= 0) continue;
          final amount = _share(m['amount'] as int, sold, back, take);
          moves.add({
            'batch_id': batch, 'medicine_id': l.medicineId,
            'bucket': l.damaged ? 'damaged' : 'ok', 'qty': take, 'amount': -amount,
          });
          returned[batch] = back + take;
          total += amount;
          left -= take;
        }
        if (left > 0) throw StoreError(tr('{0}: bill se zyada wapsi nahi ho sakti', [medicine(l.medicineId)['name']]));
      }
      return _append('return', _signed({
        'number': _nextNumber('W'),
        'ref': saleId,
        'payment': sale['body']['payment'],
        'customer': sale['body']['customer'],
        'total': total,
        'moves': moves,
      }));
    });
  }

  Json entry(String id) {
    final r = db.select('select * from entries where id = ?', [id]);
    if (r.isEmpty) throw StoreError(tr('Bill nahi mila'));
    return {...r.first, 'body': jsonDecode(r.first['body'] as String)};
  }

  /// Latest bills first; [search] matches the number or the customer.
  List<Json> bills({String search = '', int limit = 100}) => [
        for (final r in db.select('''
          select * from entries where kind = 'sale' and (?1 = ''
            or json_extract(body, '\$.number') like '%' || ?1 || '%'
            or json_extract(body, '\$.customer') like '%' || ?1 || '%')
          order by json_extract(body, '\$.at') desc limit ?2''', [search.trim(), limit]))
          {...r, 'body': jsonDecode(r['body'] as String)}
      ];

  // ---- owner's numbers

  /// The shop's day runs from 2 AM to 2 AM.
  DateTime dayStart() => dayStartOf(clock());
  DateTime dayStartOf(DateTime time) {
    final t = time.toLocal().subtract(const Duration(hours: 2));
    return DateTime(t.year, t.month, t.day, 2);
  }

  /// Sale, naqd, udhaar and profit in paisa. `unknown` counts batches without a cost.
  Json summary(DateTime from, DateTime to) {
    _ownerOnly();
    final range = [from.toUtc().toIso8601String(), to.toUtc().toIso8601String()];
    final money = db.select('''
      select coalesce(sum(kind = 'sale'), 0) bills,
        coalesce(sum(case kind when 'sale' then t else -t end), 0) sale,
        coalesce(sum(case when p = 'udhaar' then case kind when 'sale' then t else -t end end), 0) udhaar
      from (select kind, json_extract(body, '\$.total') t, json_extract(body, '\$.payment') p
        from entries where kind in ('sale', 'return')
          and json_extract(body, '\$.at') >= ? and json_extract(body, '\$.at') < ?)''', range).first;
    // A damaged return gives the money back but not the cost.
    final out = db.select('''
      select -sum(case when v.bucket = 'ok' then v.qty else 0 end) units, c.qty, c.total
      from moves v left join costs c on c.batch_id = v.batch_id
      where v.kind in ('sale', 'return') and v.at >= ? and v.at < ? group by v.batch_id''', range);
    var cost = 0, unknown = 0;
    for (final r in out) {
      if (r['total'] == null) {
        unknown++;
      } else {
        cost += ((r['units'] as int) * (r['total'] as int) / (r['qty'] as int)).round();
      }
    }
    final sale = money['sale'] as int, udhaar = money['udhaar'] as int;
    return {
      'bills': money['bills'], 'sale': sale, 'udhaar': udhaar, 'naqd': sale - udhaar,
      'profit': sale - cost, 'unknown': unknown,
    };
  }

  /// Things the owner should look at.
  List<String> alerts() => [
        for (final r in db.select('''
          select m.name, sum(v.qty) q from moves v join medicines m on m.id = v.medicine_id
          group by v.batch_id, v.bucket having q < 0'''))
          tr('{0}: stock {1} ho gaya. Shayad do device par ek saath biki, ginti kar lein.', [r['name'], r['q']]),
        for (final r in db.select('''
          select json_extract(s.body, '\$.number') n from entries s
          join entries e on e.kind = 'return' and json_extract(e.body, '\$.ref') = s.id
          join moves v on v.entry_id = e.id where s.kind = 'sale' group by s.id, v.batch_id
          having sum(v.qty) > (select -sum(x.qty) from moves x where x.entry_id = s.id and x.batch_id = v.batch_id)'''))
          tr('Bill {0}: bill se zyada wapsi hui. Shayad do device par ek hi wapsi hui.', [r['n']]),
        for (final r in db.select("select json_extract(body, '\$.number') n, kind, error from entries where error is not null"))
          tr('Server ne {0} nahi liya ({1}).', [r['n'] ?? r['kind'], r['error']]),
        for (final r in db.select("select json_extract(body, '\$.message') m from entries where kind = 'alert' order by n desc limit 20"))
          r['m'] as String,
      ];

  // ---- everything that is not stock (see khata.dart)

  /// shortcut: the server refuses these kinds, so the screens show only in the demo; add them to push() in stage 3.
  String record(String kind, Json body) {
    _ownerOnly();
    return _tx(() => _append(kind, _signed(body)));
  }

  /// Oldest first, each with its entry id.
  List<Json> records(String kind) => [
        for (final r in db.select(
            "select id, body from entries where kind = ? order by json_extract(body, '\$.at'), n", [kind]))
          {'entry': r['id'], ...jsonDecode(r['body'] as String) as Json}
      ];

  // ---- sync

  /// Waiting to go to the server, oldest first.
  List<Json> pending({int limit = 100}) => [
        for (final r in db.select(
            'select id, kind, body from entries where seq is null and error is null order by n limit ?', [limit]))
          {'id': r['id'], 'kind': r['kind'], 'body': jsonDecode(r['body'] as String)}
      ];

  int get unsynced => db.select('select count(*) c from entries where seq is null').first['c'] as int;

  void markSynced(String id, int seq) =>
      db.execute('update entries set seq = ? where id = ?', [seq, id]);

  void markRejected(String id, String error) =>
      db.execute('update entries set error = ? where id = ? and seq is null', [error, id]);

  /// Gives refused entries another chance.
  void retryRejected() => db.execute('update entries set error = null where error is not null');

  /// One page from the server and the new cursor, saved together.
  void applyRemote(List<dynamic> page, int last) => _tx(() {
        for (final e in page) {
          final id = e['id'] as String, kind = e['kind'] as String;
          final body = Json.from(e['body'] as Map);
          final known = db.select('select 1 from entries where id = ?', [id]).isNotEmpty;
          if (known) {
            db.execute('update entries set seq = ?, error = null where id = ?', [e['seq'], id]);
          } else {
            db.execute('insert into entries (id, seq, kind, body) values (?, ?, ?, ?)',
                [id, e['seq'], kind, jsonEncode(body)]);
          }
          // A medicine is last-write-wins by server order; an own edit still waiting is newer.
          if (kind == 'medicine') {
            if (db.select('''select 1 from entries where kind = 'medicine' and seq is null
                and json_extract(body, '\$.id') = ?''', [body['id']]).isEmpty) {
              _apply(id, kind, body);
            }
          } else if (!known) {
            _apply(id, kind, body);
          }
        }
        setMeta('cursor', '$last');
        setMeta('synced_at', _now());
      });

  /// Compares with the server's stock. Null when equal or when they cannot be compared yet.
  /// On a difference the stock is first worked out again from the entries.
  String? compareStock(int serverSeq, Map<String, dynamic> server) {
    if (unsynced > 0 || cursor != serverSeq) return null;
    if (_stockDiff(server) == null) return null;
    _tx(() {
      db.execute('delete from moves; delete from batches; delete from costs; delete from medicines;');
      for (final r in db.select('select id, kind, body from entries order by seq')) {
        _apply(r['id'] as String, r['kind'] as String, jsonDecode(r['body'] as String) as Json);
      }
    });
    return _stockDiff(server);
  }

  String? _stockDiff(Map<String, dynamic> server) {
    final mine = <String, int>{
      for (final r in db.select(
          "select batch_id || ':' || bucket k, sum(qty) q from moves group by batch_id, bucket having q <> 0"))
        r['k'] as String: r['q'] as int
    };
    for (final k in {...mine.keys, ...server.keys}) {
      if (mine[k] != server[k]) return '$k device=${mine[k] ?? 0} server=${server[k] ?? 0}';
    }
    return null;
  }

  void addAlert(String message) => _tx(() => _append('alert', _signed({'message': message})));

  // ---- who is using this device

  void setUser(Json me) => _tx(() {
        if ((meta('shop_id') ?? me['shop_id']) != me['shop_id']) {
          throw StoreError(tr('Is device mein doosri dukaan ka hisaab hai. Pehle logout karein.'));
        }
        // The server takes someone else's entries only from the owner.
        if (meta('user_id') != null && meta('user_id') != me['user_id'] && me['role'] != 'owner' && unsynced > 0) {
          throw StoreError(tr('{0} ke {1} entries Sync hona baqi hain. Pehle wo ya maalik login kare.', [meta('user_name'), unsynced]));
        }
        if (meta('user_id') != me['user_id'] || meta('role') != me['role']) setMeta('cursor', '0');
        for (final k in ['user_id', 'role', 'shop', 'shop_id']) {
          setMeta(k, me[k] as String);
        }
        setMeta('user_name', me['name'] as String);
        if (me['role'] != 'owner') {
          db.execute("delete from costs; delete from entries where kind in ('cost', 'alert') and seq is not null;");
        }
      });

  /// Logout: removes the shop's data from this device, but never an unsent bill.
  void wipe() {
    if (unsynced > 0) throw StoreError(tr('{0} entries Sync hona baqi hain. Net aane par logout karein.', [unsynced]));
    _tx(() => db.execute('''
      delete from moves; delete from batches; delete from costs; delete from medicines; delete from entries;
      delete from meta where key not in ('device_id', 'device_code', 'next_', 'next_W', 'lang');'''));
    db.execute('vacuum');
    db.execute('pragma wal_checkpoint(truncate)');
  }
}

/// `Rs 1,234` or `Rs 1,234.50`.
String rupees(int paisa) {
  final a = paisa.abs();
  final whole = '${a ~/ 100}'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final rest = a % 100 == 0 ? '' : '.${(a % 100).toString().padLeft(2, '0')}';
  final s = '${paisa < 0 ? '-' : ''}Rs $whole$rest';
  // Marks that keep the amount left to right inside an Urdu line.
  return lang == 'ur' ? '\u2066$s\u2069' : s;
}

/// Reads a typed amount into paisa without ever going through a double.
int? parsePaisa(String s) {
  final m = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(s.trim().replaceAll(',', ''));
  if (m == null) return null;
  return int.parse(m[1]!) * 100 + int.parse((m[2] ?? '').padRight(2, '0'));
}
