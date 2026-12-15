import 'package:symptom_engine/symptom_engine.dart';
import 'package:test/test.dart';

void main() {
  test('every condition has tests to consider, in both languages', () {
    for (final c in conditions) {
      final w = workupFor(c);
      expect(w, isNotNull, reason: '${c.id} has no workup');
      expect(w!.tests(Lang.pt), isNotEmpty, reason: c.id);
      expect(w.tests(Lang.en).length, w.tests(Lang.pt).length, reason: '${c.id}: pt and en lists differ');
      expect(w.treatment(Lang.en).length, w.treatment(Lang.pt).length, reason: '${c.id}: pt and en lists differ');
    }
  });

  test('a condition that must not be missed has no "usual treatment": it is treated once confirmed', () {
    for (final c in conditions.where((c) => c.dangerous)) {
      expect(workupFor(c)!.treatment(Lang.pt), isEmpty, reason: c.id);
    }
  });

  test('no doses in the table: the clinician prescribes', () {
    final dose = RegExp(r'\b\d+\s*(mg|g|ml|mcg|µg|ui)\b', caseSensitive: false);
    for (final c in conditions) {
      for (final l in Lang.values) {
        for (final line in workupFor(c)!.treatment(l)) {
          expect(dose.hasMatch(line), isFalse, reason: '${c.id}: "$line"');
        }
      }
    }
  });
}
