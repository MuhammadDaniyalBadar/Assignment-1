import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../ui.dart';

enum _Mode { login, join, create }

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.app, {super.key, required this.demo});
  final AppState app;
  final bool demo;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  _Mode mode = _Mode.login;
  final email = TextEditingController(), password = TextEditingController();
  final code = TextEditingController(), shop = TextEditingController(), name = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [email, password, code, shop, name]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    final server = widget.app.server!;
    String? missing;
    if (email.text.trim().isEmpty || password.text.isEmpty) missing = tr('Email aur password likhein');
    if (mode == _Mode.join && code.text.trim().isEmpty) missing = tr('Maalik se mila hua code likhein');
    if (mode == _Mode.create && (shop.text.trim().isEmpty || name.text.trim().isEmpty)) {
      missing = tr('Dukaan aur apna naam likhein');
    }
    if (missing != null) return setState(() => error = missing);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.app.signIn(email.text.trim(), password.text,
          newAccount: mode != _Mode.login,
          setUp: switch (mode) {
            _Mode.login => null,
            _Mode.join => () => server.call('join_shop', {'p_code': code.text}),
            _Mode.create => () =>
                server.call('create_shop', {'p_shop': shop.text.trim(), 'p_name': name.text.trim()}),
          });
    } on StoreError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    Widget field(TextEditingController c, String label, {bool secret = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(controller: c, obscureText: secret, decoration: InputDecoration(labelText: label)),
        );
    return _Centered(children: [
      LanguagePicker(app),
      const SizedBox(height: 24),
      if (widget.demo) ...[
        Text(tr('Namoona dukaan. Jo bhi karein, sirf is device mein rahega.'),
            textAlign: TextAlign.center, style: TextStyle(color: C.soft)),
        const SizedBox(height: 28),
        FilledButton(onPressed: () => app.demoUser('owner'), child: Text(tr('Maalik ban kar dekhein'))),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () => app.demoUser('staff'), child: Text(tr('Larka ban kar dekhein'))),
      ] else ...[
        if (app.blocked)
          Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(tr('Ye login band kar diya gaya hai. Is device ke baqi bill bhejne ke liye maalik login kare.')),
          ),
        SegmentedButton(
          segments: [
            ButtonSegment(value: _Mode.login, label: Text(tr('Login'))),
            ButtonSegment(value: _Mode.join, label: Text(tr('Code hai'))),
            ButtonSegment(value: _Mode.create, label: Text(tr('Nayi dukaan'))),
          ],
          selected: {mode},
          onSelectionChanged: (s) => setState(() => mode = s.first),
        ),
        const SizedBox(height: 20),
        if (mode == _Mode.join) field(code, tr('Maalik ka diya hua code')),
        if (mode == _Mode.create) ...[field(shop, tr('Dukaan ka naam')), field(name, tr('Aap ka naam'))],
        field(email, tr('Email')),
        field(password, tr('Password'), secret: true),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? tr('Intezar karein...') : tr('Aage'))),
      ],
    ]);
  }
}

class PinScreen extends StatefulWidget {
  const PinScreen(this.app, {super.key});
  final AppState app;
  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final pin = TextEditingController();
  String? first, error;

  @override
  void dispose() {
    pin.dispose();
    super.dispose();
  }

  void submit() {
    final text = pin.text;
    pin.clear();
    setState(() => error = null);
    if (widget.app.hasPin) {
      final e = widget.app.unlock(text);
      if (e != null) setState(() => error = e);
    } else if (text.length < 4) {
      setState(() => error = tr('Kam se kam 4 hindse likhein'));
    } else if (first == null) {
      setState(() => first = text);
    } else if (first != text) {
      setState(() {
        first = null;
        error = tr('Dono PIN alag hain, dobara chunein');
      });
    } else {
      widget.app.setPin(text);
    }
  }

  @override
  Widget build(BuildContext context) => _Centered(children: [
        Text(
          widget.app.hasPin
              ? tr('{0}, PIN likhein', [tr(widget.app.store.meta('user_name') ?? '')])
              : first == null
                  ? tr('Is device ke liye naya PIN chunein')
                  : tr('Wohi PIN dobara likhein'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: pin,
          autofocus: true,
          obscureText: true,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
          decoration: InputDecoration(labelText: 'PIN', errorText: error),
          onSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: submit, child: Text(tr('Aage'))),
        if (widget.app.hasPin)
          TextButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                        appBar: AppBar(title: Text(tr('PIN bhool gaye'))),
                        body: _Reset(widget.app)))),
            child: Text(tr('PIN bhool gaye? Password se kholein')),
          ),
      ]);
}

/// Password again, which clears the PIN. The data on the device stays.
class _Reset extends StatefulWidget {
  const _Reset(this.app);
  final AppState app;
  @override
  State<_Reset> createState() => _ResetState();
}

class _ResetState extends State<_Reset> {
  final email = TextEditingController(), password = TextEditingController();
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    try {
      await widget.app.signIn(email.text.trim(), password.text);
      if (mounted) Navigator.pop(context);
    } on StoreError catch (e) {
      if (mounted) setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => _Centered(children: [
        TextField(controller: email, decoration: InputDecoration(labelText: tr('Email'))),
        const SizedBox(height: 12),
        TextField(
            controller: password,
            obscureText: true,
            decoration: InputDecoration(labelText: tr('Password'), errorText: error)),
        const SizedBox(height: 12),
        FilledButton(onPressed: submit, child: Text(tr('Kholein'))),
      ]);
}

class _Centered extends StatelessWidget {
  const _Centered({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: Logo(size: 76)),
                const SizedBox(height: 18),
                Text(brand, textAlign: TextAlign.center, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                ...children,
              ]),
            ),
          ),
        ),
      );
}

/// The shop's mark: a capsule on bottle green.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(size * .26)),
        alignment: Alignment.center,
        child: Transform.rotate(
          angle: -.785,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: size * .31, height: size * .27, color: Colors.white),
              Container(width: size * .31, height: size * .27, color: C.haldi),
            ]),
          ),
        ),
      );
}
