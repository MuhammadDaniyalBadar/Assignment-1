import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'store.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> ask(BuildContext context, String question, {String yes = 'Haan', String? no = 'Nahi'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(question),
        actions: [
          if (no != null) TextButton(onPressed: () => Navigator.pop(c, false), child: Text(no)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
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
      await ask(context, e.message, yes: 'Theek hai', no: null);
      return false;
    }
    if (!await ask(context, e.message, yes: 'Haan, sahi hai')) return false;
    if (!context.mounted) return false;
    return guard(context, (_) => action(true));
  }
}

/// 25 goli of a pack of 10 is `2 dabba + 5 goli`.
String quantity(Json m, int units) {
  final pack = m['pack_size'] as int, unit = m['unit'];
  if (pack == 1 || units.abs() < pack) return '$units $unit';
  final rest = units.remainder(pack);
  return '${units ~/ pack} dabba${rest == 0 ? '' : ' + $rest $unit'}';
}

String dateTime(String iso) {
  final t = DateTime.parse(iso).toLocal();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(t.day)}-${two(t.month)}-${t.year}  ${two(t.hour)}:${two(t.minute)}';
}

class SyncChip extends StatelessWidget {
  const SyncChip(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final n = app.store.unsynced;
    final (icon, text) = switch (app) {
      _ when app.server == null => (Icons.science, 'Demo'),
      _ when app.syncError != null => (Icons.error_outline, 'Sync ruka hai'),
      _ when n > 0 => (Icons.cloud_upload, '$n Sync hona baqi'),
      _ when app.online => (Icons.cloud_done, 'Sync'),
      _ => (Icons.cloud_off, 'Net nahi'),
    };
    return ActionChip(avatar: Icon(icon, size: 18), label: Text(text), onPressed: app.sync);
  }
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
            Expanded(child: NumberField(packs, 'Dabba', onSubmitted: done, onChanged: (_) => setState(() {}))),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: NumberField(loose, '${m['unit']}',
                  autofocus: true, onSubmitted: done, onChanged: (_) => setState(() {}))),
        ]),
        const SizedBox(height: 12),
        Text(
          tooMany ? 'Sirf ${quantity(m, widget.max!)} hai' : '${pack > 1 ? '1 dabba = $pack ${m['unit']}\n' : ''}Kul: $total ${m['unit']}',
          style: tooMany ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Rehne dein')),
        FilledButton(onPressed: total > 0 && !tooMany ? done : null, child: const Text('Theek hai')),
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
        padding: const EdgeInsets.all(12),
        child: TextField(
          autofocus: widget.autofocus,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Dawa ya company dhoondein'),
          onChanged: (v) => setState(() => query = v),
        ),
      ),
      Expanded(
        child: found.isEmpty
            ? const Center(child: Text('Koi dawa nahi mili'))
            : ListView.builder(itemCount: found.length, itemBuilder: (_, i) => widget.tile(found[i])),
      ),
    ]);
  }
}
