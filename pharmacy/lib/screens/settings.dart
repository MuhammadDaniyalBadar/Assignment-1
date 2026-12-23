import 'package:flutter/material.dart';

import '../app_state.dart';
import '../demo.dart';
import '../store.dart';
import '../ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen(this.app, {super.key});
  final AppState app;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<dynamic>? members;
  AppState get app => widget.app;

  @override
  void initState() {
    super.initState();
    load();
  }

  /// Runs a server call; without net it says so.
  Future<T?> online<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      if (mounted) toast(context, 'Is ke liye net chahiye');
      return null;
    }
  }

  Future<void> load() async {
    if (app.server == null || !app.store.isOwner) return;
    final m = await online(() => app.server!.call('list_members'));
    if (mounted && m != null) setState(() => members = m as List);
  }

  Future<void> addStaff() async {
    final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
    if (name == null || name.trim().isEmpty) return;
    final code = await online(() => app.server!.call('create_join_code', {'p_name': name.trim()}));
    if (code == null || !mounted) return;
    await ask(context,
        '${name.trim()} ka code:\n\n$code\n\nApp mein "Code hai" chun kar ye likhe. Code ek dafa aur 24 ghante tak chalega.',
        yes: 'Theek hai', no: null);
  }

  Future<void> logout() async {
    if (!await ask(context, 'Logout se dukaan ka hisaab is device se mit jayega. Server par mehfooz rahega. Logout karein?')) {
      return;
    }
    try {
      await app.signOut();
      if (mounted) Navigator.pop(context);
    } on StoreError catch (e) {
      if (mounted) await ask(context, e.message, yes: 'Theek hai', no: null);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final s = app.store;
          final synced = s.meta('synced_at');
          return Scaffold(
            appBar: AppBar(title: const Text('Settings')),
            body: PageList(children: [Panel(children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: Text('${s.meta('user_name')} (${s.isOwner ? 'maalik' : 'larka'})'),
                subtitle: Text('${s.meta('shop')}  Device ${s.meta('device_code') ?? 'D1'}'),
              ),
              if (app.server != null)
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: Text(app.syncError ?? '${s.unsynced} entries Sync hona baqi'),
                  subtitle: Text('Aakhri Sync: ${synced == null ? 'abhi nahi hua' : dateTime(synced)}'),
                  trailing: TextButton(
                      onPressed: () {
                        s.retryRejected();
                        app.sync();
                      },
                      child: const Text('Sync karein')),
                ),
              if (members != null) ...[
                  ListTile(
                    title: const Text('Dukaan ke log'),
                    trailing: FilledButton(onPressed: addStaff, child: const Text('Larka shamil karein'))),
                for (final m in members!)
                  SwitchListTile(
                    title: Text(m['name'] as String),
                    subtitle: Text(m['role'] == 'owner' ? 'maalik' : m['active'] == true ? 'larka' : 'login band'),
                    value: m['active'] as bool,
                    onChanged: m['role'] == 'owner'
                        ? null
                        : (v) async {
                            await online(() => app.server!
                                .call('set_member_active', {'p_user': m['user_id'], 'p_active': v}));
                            await load();
                          },
                  ),
              ],
              if (app.hasPin)
                ListTile(
                    leading: const Icon(Icons.lock),
                    title: const Text('Screen lock karein'),
                    onTap: () {
                      Navigator.pop(context);
                      app.lock();
                    }),
              if (app.server == null) ...[
                ListTile(
                    leading: const Icon(Icons.switch_account),
                    title: const Text('Maalik ya larka badlein'),
                    onTap: () {
                      Navigator.pop(context);
                      app.signOut();
                    }),
                ListTile(
                    leading: const Icon(Icons.restart_alt),
                    title: const Text('Namoona dukaan dobara shuru karein'),
                    subtitle: const Text('Aap ki daali hui entries mit jayengi'),
                    onTap: () async {
                      if (!await ask(context, 'Namoona dukaan shuru se bana dein? Aap ki daali hui entries mit jayengi.')) return;
                      final role = s.meta('role')!;
                      resetDemo(s);
                      app.demoUser(role);
                      if (context.mounted) Navigator.pop(context);
                    }),
              ] else
                ListTile(leading: const Icon(Icons.logout), title: const Text('Logout'), onTap: logout),
            ])]),
          );
        },
      );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final name = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Larke ka naam'),
        content: TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Naam')),
        actions: [FilledButton(onPressed: () => Navigator.pop(context, name.text), child: const Text('Code banayein'))],
      );
}
