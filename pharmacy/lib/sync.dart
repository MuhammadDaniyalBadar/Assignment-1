import 'lang.dart';
import 'store.dart';

/// The server calls the app needs. Supabase in the app, plain Postgres in tests.
abstract class Server {
  Future<dynamic> call(String function, [Json args]);
}

/// Sends what is waiting, fetches what is new, compares the stock.
/// Safe to stop at any point and to run again.
Future<void> syncOnce(Store store, Server server) async {
  store.setUser(Json.from(await server.call('me') as Map));

  while (true) {
    final batch = store.pending();
    if (batch.isEmpty) break;
    final results = await server.call('push', {'p_device': store.meta('device_id'), 'p_entries': batch}) as List;
    for (final r in results) {
      final id = r['id'] as String, error = r['error'] as String?;
      if (error == null) {
        store.markSynced(id, r['seq'] as int);
        continue;
      }
      store.markRejected(id, error);
      final e = batch.firstWhere((e) => e['id'] == id);
      if (e['kind'] != 'alert') {
        store.addAlert(tr('Server ne {0} nahi liya ({1}).', [e['body']['number'] ?? e['kind'], error]));
      }
    }
  }
  await _pull(store, server);

  final check = await server.call('stock_check') as Map;
  final diff = store.compareStock(check['seq'] as int, Json.from(check['stock'] as Map));
  if (diff == null) {
    if (store.unsynced == 0) store.setMeta('last_diff', null);
  } else if (store.meta('last_diff') != diff) {
    store.setMeta('last_diff', diff);
    store.addAlert(tr('{0}: device aur server ka stock barabar nahi ({1}).', [store.meta('device_code'), diff]));
  }
}

Future<void> _pull(Store store, Server server) async {
  while (true) {
    final page = await server.call('pull', {'p_after': store.cursor}) as Map;
    store.applyRemote(page['entries'] as List, page['last'] as int);
    if (page['more'] != true) return;
  }
}
