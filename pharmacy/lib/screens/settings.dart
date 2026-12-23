import 'package:flutter/material.dart';

import '../app_state.dart';
import '../demo.dart';
import '../lang.dart';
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
      if (mounted) toast(context, tr('Is ke liye net chahiye'));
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
        tr('{0} ka code:\n\n{1}\n\nApp mein "Code hai" chun kar ye likhe. Code ek dafa aur 24 ghante tak chalega.', [name.trim(), code]),
        yes: tr('Theek hai'), canRefuse: false);
  }

  Future<void> logout() async {
    if (!await ask(context, tr('Logout se dukaan ka hisaab is device se mit jayega. Server par mehfooz rahega. Logout karein?'))) {
      return;
    }
    try {
      await app.signOut();
      if (mounted) Navigator.pop(context);
    } on StoreError catch (e) {
      if (mounted) await ask(context, e.message, yes: tr('Theek hai'), canRefuse: false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          final s = app.store;
          final synced = s.meta('synced_at');
          return Scaffold(
            appBar: AppBar(title: Text(tr('Settings'))),
            body: PageList(children: [Panel(children: [
              ListTile(
                leading: const Icon(Icons.person),
                title: Text(tr(s.meta('user_name') ?? '')),
                subtitle: Text(tr('{0}  Device {1}', [tr(s.meta('shop') ?? ''), s.meta('device_code') ?? 'D1'])),
                trailing: Tag(s.isOwner ? tr('maalik') : tr('larka'), Tone.good),
              ),
              ListTile(leading: const Icon(Icons.translate), title: Text(tr('Zubaan'))),
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: LanguagePicker(app)),
              if (app.server != null)
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: Text(app.syncError ?? tr('{0} entries Sync hona baqi', [s.unsynced])),
                  subtitle: Text(tr('Aakhri Sync: {0}', [synced == null ? tr('abhi nahi hua') : dateTime(synced)])),
                  trailing: TextButton(
                      onPressed: () {
                        s.retryRejected();
                        app.sync();
                      },
                      child: Text(tr('Sync karein'))),
                ),
              if (members != null) ...[
                  ListTile(
                    title: Text(tr('Dukaan ke log')),
                    trailing: FilledButton(onPressed: addStaff, child: Text(tr('Larka shamil karein')))),
                for (final m in members!)
                  SwitchListTile(
                    title: Text(m['name'] as String),
                    subtitle: Text(m['role'] == 'owner' ? tr('maalik') : m['active'] == true ? tr('larka') : tr('login band')),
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
                    title: Text(tr('Screen lock karein')),
                    onTap: () {
                      Navigator.pop(context);
                      app.lock();
                    }),
              if (app.server == null) ...[
                ListTile(
                    leading: const Icon(Icons.switch_account),
                    title: Text(tr('Maalik ya larka badlein')),
                    onTap: () {
                      Navigator.pop(context);
                      app.signOut();
                    }),
                ListTile(
                    leading: const Icon(Icons.restart_alt),
                    title: Text(tr('Namoona dukaan dobara shuru karein')),
                    subtitle: Text(tr('Aap ki daali hui entries mit jayengi')),
                    onTap: () async {
                      if (!await ask(context, tr('Namoona dukaan shuru se bana dein? Aap ki daali hui entries mit jayengi.'))) return;
                      final role = s.meta('role')!;
                      resetDemo(s);
                      app.demoUser(role);
                      if (context.mounted) Navigator.pop(context);
                    }),
              ] else
                ListTile(leading: const Icon(Icons.logout), title: Text(tr('Logout')), onTap: logout),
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
        title: Text(tr('Larke ka naam')),
        content: TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('Naam'))),
        actions: [FilledButton(onPressed: () => Navigator.pop(context, name.text), child: Text(tr('Code banayein')))],
      );
}
