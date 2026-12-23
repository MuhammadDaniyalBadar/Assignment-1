import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:url_launcher/url_launcher.dart';

import 'app_state.dart';
import 'khata.dart';
import 'lang.dart';
import 'store.dart';
import 'theme.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> ask(BuildContext context, String question, {String? yes, bool canRefuse = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          if (canRefuse) TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Nahi'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes ?? tr('Haan'))),
        ],
      ),
    ) ??
    false;

/// Runs [action] and shows a broken rule instead of failing. When the rule can be
/// confirmed it asks, then runs again with `true`. True when the action went through.
Future<bool> guard(BuildContext context, void Function(bool confirmed) action) async {
  try {
    action(false);
    return true;
  } on StoreError catch (e) {
    if (!e.canConfirm) {
      await ask(context, e.message, yes: tr('Theek hai'), canRefuse: false);
      return false;
    }
    if (!await ask(context, e.message, yes: tr('Haan, sahi hai'))) return false;
    if (!context.mounted) return false;
    return guard(context, (_) => action(true));
  }
}

/// 25 goli of a pack of 10 is `2 dabba + 5 goli`.
String quantity(Json m, int units) {
  final pack = m['pack_size'] as int;
  if (pack == 1 || units.abs() < pack) return '$units ${unitName(m['unit'], units)}';
  final rest = units.remainder(pack);
  final packs = units ~/ pack;
  return '$packs ${unitName('dabba', packs)}${rest == 0 ? '' : ' + $rest ${unitName(m['unit'], rest)}'}';
}

String dateTime(String iso) {
  final t = DateTime.parse(iso).toLocal();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(t.day)}-${two(t.month)}-${t.year}  ${two(t.hour)}:${two(t.minute)}';
}

/// A white page of the register.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.title, this.action, this.padding = EdgeInsets.zero});
  final List<Widget> children;
  final String? title;
  final Widget? action;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 0, 8),
              child: Row(children: [
                Expanded(child: Text(title!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                ?action,
              ]),
            ),
          Material(
            color: Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.line)),
            child: Padding(
              padding: padding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, c) in children.indexed) ...[
                  if (i > 0 && padding == EdgeInsets.zero) const Divider(indent: 16, endIndent: 16),
                  c,
                ],
              ]),
            ),
          ),
        ]),
      );
}

/// A scrolling page, kept to a readable width on a computer.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children, this.width = 760});
  final List<Widget> children;
  final double width;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => ListView(
          padding: EdgeInsets.fromLTRB(
              box.maxWidth > width + 32 ? (box.maxWidth - width) / 2 : 16, 8,
              box.maxWidth > width + 32 ? (box.maxWidth - width) / 2 : 16, 32),
          children: children,
        ),
      );
}

enum Tone { good, look, bad, quiet }

class Tag extends StatelessWidget {
  const Tag(this.text, this.tone, {super.key});
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.good => (C.mint, C.deep),
      Tone.look => (C.haldiBg, C.haldiInk),
      Tone.bad => (C.redBg, C.red),
      Tone.quiet => (C.paper, C.soft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(text,
          style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w600, fontFeatures: figures)),
    );
  }
}

class IconBox extends StatelessWidget {
  const IconBox(this.icon, {super.key, this.tone = Tone.good});
  final IconData icon;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      Tone.good => (C.mint, C.green),
      Tone.look => (C.haldiBg, C.haldiInk),
      Tone.bad => (C.redBg, C.red),
      Tone.quiet => (C.paper, C.soft),
    };
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: fg, size: 22),
    );
  }
}

/// Label on the left, amount on the right.
class AmountRow extends StatelessWidget {
  const AmountRow(this.label, this.amount, {super.key, this.bold = false, this.color});
  final String label, amount;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: bold ? 16 : 14.5, color: bold ? C.ink : C.soft, fontWeight: bold ? FontWeight.w700 : null))),
          Text(amount,
              style: TextStyle(
                  fontSize: bold ? 18 : 15, fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  color: color ?? C.ink, fontFeatures: figures)),
        ]),
      );
}

/// Two lines at the end of a ListTile, made to fit the tile's height.
class Trail extends StatelessWidget {
  const Trail(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 140),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerEnd,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: children),
        ),
      );
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconBox(icon, tone: Tone.quiet),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: C.soft)),
          ]),
        ),
      );
}

/// WhatsApp's *bold* on screen as bold.
class _Bubble extends StatelessWidget {
  const _Bubble(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(
          color: Color(0xFFE3F7D3),
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(14), bottomLeft: Radius.circular(14), bottomRight: Radius.circular(14)),
        ),
        child: Text.rich(
          TextSpan(children: [
            for (final (i, part) in text.split('*').indexed)
              TextSpan(text: part, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null)
          ]),
          style: const TextStyle(fontSize: 14.5, height: 1.45),
        ),
      );
}

/// Shows a ready message; one button opens WhatsApp with it. True when WhatsApp opened.
Future<bool> sendMessage(BuildContext context, {required String to, required String text, String phone = ''}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(to, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(tr('Message tayyar hai. WhatsApp mein sirf Send dabana hai.'), style: TextStyle(color: C.soft)),
            const SizedBox(height: 14),
            Flexible(child: SingleChildScrollView(child: _Bubble(text))),
            const SizedBox(height: 16),
            Row(children: [
              OutlinedButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: text));
                    toast(context, tr('Message copy ho gaya'));
                    Navigator.pop(c, false);
                  },
                  child: Text(tr('Copy'))),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.send, size: 18),
                  label: Text(tr('WhatsApp par bhejein')),
                  onPressed: () async {
                    var ok = false;
                    try {
                      ok = await launchUrl(whatsapp(phone, text), mode: LaunchMode.externalApplication);
                    } on PlatformException {
                      ok = false;
                    }
                    if (!c.mounted) return;
                    Navigator.pop(c, ok);
                    if (!ok && context.mounted) toast(context, tr('WhatsApp nahi khula. Message copy karke bhejein.'));
                  },
                ),
              ),
            ]),
          ]),
        ),
      ),
    ) ??
    false;

/// A small form in a sheet; [save] throws [StoreError] to keep it open. True when saved.
Future<bool> showForm(BuildContext context, String title, List<Widget> fields, void Function() save) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            ...fields,
            FilledButton(
                onPressed: () async {
                  if (await guard(c, (_) => save()) && c.mounted) Navigator.pop(c, true);
                },
                child: Text(tr('Save'))),
          ]),
        ),
      ),
    ) ??
    false;

IconData unitIcon(Object? unit) => switch (unit) {
      'bottle' => Icons.medication_liquid,
      'injection' => Icons.vaccines,
      'tube' || 'sachet' => Icons.sanitizer,
      _ => Icons.medication,
    };

class SyncChip extends StatelessWidget {
  const SyncChip(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final n = app.store.unsynced;
    final (icon, text) = switch (app) {
      _ when app.server == null => (Icons.science, tr('Demo')),
      _ when app.syncError != null => (Icons.error_outline, tr('Sync ruka hai')),
      _ when n > 0 => (Icons.cloud_upload, tr('{0} Sync hona baqi', [n])),
      _ when app.online => (Icons.cloud_done, tr('Sync')),
      _ => (Icons.cloud_off, tr('Net nahi')),
    };
    return ActionChip(avatar: Icon(icon, size: 17, color: C.green), label: Text(text), onPressed: app.sync);
  }
}

/// English, Roman Urdu or Urdu, for the whole app.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => SegmentedButton(
        showSelectedIcon: false,
        segments: [for (final l in languages.entries) ButtonSegment(value: l.key, label: Text(l.value))],
        selected: {lang},
        onSelectionChanged: (s) => app.setLang(s.first),
      );
}

class NumberField extends StatelessWidget {
  const NumberField(this.controller, this.label, {super.key, this.decimal = false, this.autofocus = false, this.onSubmitted, this.onChanged});
  final TextEditingController controller;
  final String label;
  final bool decimal, autofocus;
  final VoidCallback? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(decimal ? r'[\d.]' : r'\d')),
          LengthLimitingTextInputFormatter(9),
        ],
        decoration: InputDecoration(labelText: label),
        onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        onChanged: onChanged,
      );
}

/// Dabba and loose units for [m]; pops the total in units.
class QuantityDialog extends StatefulWidget {
  const QuantityDialog(this.m, {super.key, this.initial = 0, this.max, this.title});
  final Json m;
  final int initial;
  final int? max;
  final String? title;
  @override
  State<QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<QuantityDialog> {
  late final int pack = widget.m['pack_size'] as int;
  late final packs = TextEditingController(text: _text(pack == 1 ? 0 : widget.initial ~/ pack));
  late final loose = TextEditingController(text: _text(pack == 1 ? widget.initial : widget.initial % pack));
  static String _text(int n) => n == 0 ? '' : '$n';

  int get total => (int.tryParse(packs.text) ?? 0) * pack + (int.tryParse(loose.text) ?? 0);

  @override
  void dispose() {
    packs.dispose();
    loose.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final tooMany = widget.max != null && total > widget.max!;
    void done() {
      if (total > 0 && !tooMany) Navigator.pop(context, total);
    }

    return AlertDialog(
      title: Text(widget.title ?? m['name'] as String),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (pack > 1) ...[
            Expanded(child: NumberField(packs, tr('Dabba'), onSubmitted: done, onChanged: (_) => setState(() {}))),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: NumberField(loose, unitName(m['unit'], 2),
                  autofocus: true, onSubmitted: done, onChanged: (_) => setState(() {}))),
        ]),
        const SizedBox(height: 12),
        Text(
          tooMany ? tr('Sirf {0} hai', [quantity(m, widget.max!)]) : '${pack > 1 ? '${tr('1 dabba = {0} {1}', [pack, unitName(m['unit'], pack)])}\n' : ''}${tr('Kul: {0} {1}', [total, unitName(m['unit'], total)])}',
          style: tooMany ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Rehne dein'))),
        FilledButton(onPressed: total > 0 && !tooMany ? done : null, child: Text(tr('Theek hai'))),
      ],
    );
  }
}

Future<int?> askQuantity(BuildContext context, Json m, {int initial = 0, int? max, String? title}) => showDialog<int>(
    context: context, builder: (_) => QuantityDialog(m, initial: initial, max: max, title: title));

/// A search box over a list of medicines.
class MedicineList extends StatefulWidget {
  const MedicineList({super.key, required this.items, required this.tile, this.autofocus = false});
  final List<Json> items;
  final Widget Function(Json m) tile;
  final bool autofocus;
  @override
  State<MedicineList> createState() => _MedicineListState();
}

class _MedicineListState extends State<MedicineList> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final words = query.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    final found = [
      for (final m in widget.items)
        if (words.every('${m['name']} ${m['company']}'.toLowerCase().contains)) m
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: TextField(
          autofocus: widget.autofocus,
          decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: tr('Dawa ya company dhoondein')),
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      Expanded(
        child: found.isEmpty
            ? Empty(Icons.search_off, tr('Koi dawa nahi mili'))
            : Material(
                color: Colors.white,
                child: ListView.separated(
                    // Room for the button that floats over the stock list.
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: found.length,
                    separatorBuilder: (_, _) => const Divider(indent: 74),
                    itemBuilder: (_, i) => widget.tile(found[i]))),
      ),
    ]);
  }
}
