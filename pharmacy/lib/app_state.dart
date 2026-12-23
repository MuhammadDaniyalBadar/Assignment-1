import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'lang.dart';
import 'store.dart';
import 'sync.dart';

class SupabaseServer implements Server {
  @override
  Future<dynamic> call(String function, [Json args = const {}]) => Supabase.instance.client
      .rpc(function, params: args)
      .timeout(const Duration(seconds: 30));
}

/// The store plus sync, login and PIN. Screens rebuild when it notifies.
class AppState extends ChangeNotifier {
  /// [server] is null in the demo, where nothing leaves the device.
  AppState(this.store, this.server) {
    lang = store.meta('lang') ?? lang;
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => sync());
    sync();
  }

  final Store store;
  final Server? server;
  late final Timer _timer;
  bool unlocked = false, online = false, _syncing = false, _again = false;
  String? syncError;

  /// The demo asks on every start whom to be.
  bool get signedIn => store.meta('user_id') != null && (server != null || unlocked);
  bool get blocked => store.meta('blocked') != null;

  void setLang(String to) {
    store.setMeta('lang', to);
    lang = to;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Call after anything was saved.
  void changed() {
    notifyListeners();
    sync();
  }

  Future<void> sync() async {
    if (server == null || !signedIn) return;
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      await syncOnce(store, server!);
      online = true;
      syncError = null;
      store.setMeta('blocked', null);
    } on PostgrestException catch (e) {
      online = true;
      syncError = e.message;
      if (e.message == 'disabled') store.setMeta('blocked', '1');
    } on StoreError catch (e) {
      syncError = e.message;
    } catch (e) {
      online = false;
      syncError = null;
      debugPrint('sync: $e');
    }
    _syncing = false;
    notifyListeners();
    if (_again) {
      _again = false;
      unawaited(sync());
    }
  }

  // ---- login

  /// [setUp] runs between sign-in and the first sync: creating or joining a shop.
  Future<void> signIn(String email, String password, {bool newAccount = false, Future<void> Function()? setUp}) async {
    final auth = Supabase.instance.client.auth;
    try {
      if (newAccount) {
        final r = await auth.signUp(email: email, password: password);
        if (r.session == null) throw StoreError(tr('Email par link aaya hai. Us par click karke login karein.'));
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
      if (setUp != null) await setUp();
      final me = Json.from(await server!.call('me') as Map);
      store.setUser(me);
      final id = store.meta('device_id') ?? const Uuid().v4();
      store.setMeta('device_id', id);
      store.setMeta('device_code',
          await server!.call('register_device', {'p_id': id, 'p_mobile': Platform.isAndroid || Platform.isIOS}) as String);
    } on AuthException catch (e) {
      throw StoreError(e is AuthRetryableFetchException ? tr(_noNet) : tr('Login nahi hua: {0}', [e.message]));
    } on PostgrestException catch (e) {
      throw StoreError(tr(const {
            'not_member': 'Ye login kisi dukaan mein shamil nahi',
            'disabled': 'Ye login band hai. Maalik se baat karein.',
            'bad_code': 'Code ghalat ya purana hai',
          }[e.message] ?? tr('Server: {0}', [e.message])));
    } on SocketException {
      throw StoreError(tr(_noNet));
    } on TimeoutException {
      throw StoreError(tr(_noNet));
    }
    store.setMeta('blocked', null);
    store.setMeta('pin', null);
    unlocked = false;
    changed();
  }

  static const _noNet = 'Pehli dafa login ke liye net chahiye';

  void demoUser(String role) {
    store.setMeta('user_id', 'demo');
    store.setMeta('role', role);
    store.setMeta('user_name', role == 'owner' ? 'Maalik' : 'Hamza');
    store.setMeta('shop', 'Demo Medical Store');
    unlocked = true;
    notifyListeners();
  }

  Future<void> signOut() async {
    if (server != null) {
      await sync();
      store.wipe();
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } else {
      store.setMeta('user_id', null);
    }
    unlocked = false;
    notifyListeners();
  }

  // ---- PIN: a screen lock for this device, checked without net

  bool get hasPin => store.meta('pin') != null;

  void setPin(String pin) {
    final r = Random.secure();
    final salt = base64Encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
    store.setMeta('pin', '$salt:${_hash(pin, salt)}');
    store.setMeta('pin_fails', null);
    unlocked = true;
    notifyListeners();
  }

  static String _hash(String pin, String salt) {
    final h = Hmac(sha256, utf8.encode(pin));
    var d = h.convert(utf8.encode(salt)).bytes;
    for (var i = 0; i < 20000; i++) {
      d = h.convert(d).bytes;
    }
    return base64Encode(d);
  }

  /// Null when right, else what to show.
  String? unlock(String pin) {
    final fails = (store.meta('pin_fails') ?? '0:0').split(':').map(int.parse).toList();
    final wait = fails[1] - DateTime.now().millisecondsSinceEpoch;
    if (wait > 0) return tr('{0} second baad koshish karein', [wait ~/ 1000 + 1]);
    final [salt, hash] = store.meta('pin')!.split(':');
    if (_hash(pin, salt) == hash) {
      store.setMeta('pin_fails', null);
      unlocked = true;
      notifyListeners();
      return null;
    }
    final n = fails[0] + 1;
    final until = n % 5 == 0 ? DateTime.now().add(const Duration(minutes: 1)).millisecondsSinceEpoch : 0;
    store.setMeta('pin_fails', '$n:$until');
    return tr('PIN ghalat hai');
  }

  void lock() {
    if (!hasPin) return;
    unlocked = false;
    notifyListeners();
  }
}
