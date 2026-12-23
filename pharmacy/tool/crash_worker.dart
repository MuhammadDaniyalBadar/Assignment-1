// Saves bills and returns as fast as it can until it is killed. Used by test/crash_test.dart.
import 'dart:io';

import 'package:pharmacy/store.dart';

void main(List<String> args) {
  final s = Store.open(args.single);
  final med = s.medicines().single['id'] as String;
  for (var i = 0;; i++) {
    final id = s.sell({med: 7});
    stdout.writeln(id);
    if (i % 3 == 0) stdout.writeln(s.takeBack(id, [ReturnLine(med, 2)]));
  }
}
