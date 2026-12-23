import 'dart:convert';

import 'package:pharmacy/store.dart';
import 'package:pharmacy/sync.dart';
import 'package:postgres/postgres.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

/// Talks to the real functions as one signed-in user. See tool/test_db.sh.
class PgServer implements Server {
  PgServer(this.db, this.user);
  final Connection db;
  final String user;

  /// Set to break the call before it is sent, or after the server has committed.
  bool failBefore = false, failAfter = false;

  static Future<Connection> connect() => Connection.open(
      Endpoint(host: '/tmp/.s.PGSQL.54999', database: 'postgres', username: 'postgres', isUnixSocket: true),
      settings: const ConnectionSettings(sslMode: SslMode.disable));

  @override
  Future<dynamic> call(String function, [Json args = const {}]) async {
    if (failBefore) throw Exception('net nahi');
    final named = args.keys.map((k) => '$k => @$k${k == 'p_entries' ? ':jsonb' : ''}').join(', ');
    final r = await db.runTx((tx) async {
      await tx.execute(Sql.named("select set_config('request.jwt.claim.sub', @u, true)"), parameters: {'u': user});
      await tx.execute('set local role authenticated');
      return tx.execute(Sql.named('select public.$function($named)::text'), parameters: args);
    });
    if (failAfter) throw Exception('jawab nahi aaya');
    final t = r.first.first as String?;
    try {
      return t == null ? null : jsonDecode(t);
    } on FormatException {
      return t;
    }
  }
}

Store ownerStore([Database? db, DateTime Function()? clock]) =>
    Store(db ?? sqlite3.openInMemory(), clock: clock)
      ..setMeta('role', 'owner')
      ..setMeta('user_id', 'u')
      ..setMeta('user_name', 'Maalik');

class Shop {
  Shop(this.owner, this.staff);
  final PgServer owner, staff;

  static Future<Shop> create(Connection db) async {
    final o = PgServer(db, const Uuid().v4()), s = PgServer(db, const Uuid().v4());
    await o.call('create_shop', {'p_shop': 'Test', 'p_name': 'Maalik'});
    final code = await o.call('create_join_code', {'p_name': 'Hamza'});
    await s.call('join_shop', {'p_code': '$code'});
    return Shop(o, s);
  }

  /// A new device, signed in and synced.
  Future<Store> device(PgServer who, {bool mobile = true, DateTime Function()? clock}) async {
    final d = Store(sqlite3.openInMemory(), clock: clock);
    final id = const Uuid().v4();
    d.setMeta('device_id', id);
    d.setMeta('device_code', await who.call('register_device', {'p_id': id, 'p_mobile': mobile}) as String);
    await syncOnce(d, who);
    return d;
  }
}

int units(Store s, String med) => s.stock().firstWhere((m) => m['id'] == med)['ok'] as int;
