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

  test('tests in order: what to order first, then what only some patients need', () {
    final acs = workupFor(conditions.firstWhere((c) => c.id == 'acs'))!;
    expect(acs.first(Lang.pt).first, 'ECG de 12 derivações nos primeiros 10 minutos');
    expect(acs.ifNeeded(Lang.pt), isEmpty);
    final pe = workupFor(conditions.firstWhere((c) => c.id == 'pe'))!;
    expect(pe.ifNeeded(Lang.pt), contains('D-dímeros se a probabilidade for baixa'));
    expect(pe.ifNeeded(Lang.en), contains('D-dimer if probability is low'));
    final meningitis = workupFor(conditions.firstWhere((c) => c.id == 'meningitis'))!;
    expect(meningitis.first(Lang.pt), contains('Antibiótico empírico sem esperar pelos exames'), reason: 'urgent, not "if needed"');
    for (final c in conditions) {
      for (final l in Lang.values) {
        final w = workupFor(c)!;
        expect([...w.first(l), ...w.ifNeeded(l)].length, w.tests(l).length, reason: c.id);
      }
    }
  });

  test('a pattern over time says what to order for the common cause', () {
    final now = DateTime(2026, 12, 15);
    Visit v(int m, Set<String> p) => Visit(DateTime(now.year, now.month - m, 10), p);
    final crossing = longitudinalPattern([
      v(13, {'fatigue', 'myalgia'}), v(9, {'headache'}), v(5, {'rash', 'knee_pain'}), v(0, {'confusion', 'headache', 'fatigue'}),
    ], now: now)!;
    expect(crossing.tests(Lang.en), containsAll(['ANA (antinuclear antibodies)', 'ESR and CRP']));
    final palpitations = longitudinalPattern([v(6, {'palpitations'}), v(3, {'palpitations'}), v(1, {'palpitations'})], now: now)!;
    expect(palpitations.tests(Lang.pt), contains('Holter de 24 horas'));
    expect(palpitations.tests(Lang.pt), isNot(contains('ANA (anticorpos antinucleares)')));
  });

  test("the patient's story in the order a clinician writes it", () {
    final e = extract(parseTranscript(
        'Médico: É homem ou mulher?\nDoente: Sou uma mulher.\nMédico: Que idade tem?\nDoente: Tenho 34 anos.\n'
        'Doente: Dói-me a cabeça há duas semanas e ando cansada. A dor é 6/10. Já tive um cancro.\nMédico: Tem febre?\nDoente: Não.'));
    final story = {for (final (k, v) in patientStory(e, Lang.pt)) k: v};
    expect(story['Quem'], 'Mulher, 34 anos');
    expect(story['Queixa principal'], contains('Dor de cabeça'));
    expect(story['Intensidade'], '6/10');
    expect(story['Antecedentes'], contains('cancro'));
    expect(story['Já excluído'], contains('Febre'));
  });
}

