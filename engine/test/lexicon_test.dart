import 'package:symptom_engine/symptom_engine.dart';
import 'package:test/test.dart';

/// The app suggests each concept's question, and the patient answers yes or
/// no. That only works if the question is read back as that concept.
void main() {
  for (final lang in Lang.values) {
    test('every suggested question is understood as its own concept (${lang.name})', () {
      final misses = <String>[];
      for (final c in concepts) {
        for (final sex in [Sex.male, Sex.female]) {
          final q = c.ask(lang, sex: sex);
          if (q == null) continue;
          final found = questionFindings(q, lang, answer: true).map((f) => f.concept.id).toSet();
          if (!found.contains(c.id)) misses.add('${c.id}: "$q" → $found');
        }
      }
      expect(misses, isEmpty, reason: misses.join('\n'));
    });

    test('every concept has phrases (${lang.name})', () {
      expect([for (final c in concepts) if (c.phrasesFor(lang).isEmpty) c.id], isEmpty);
    });
  }

  test('a yes to "any blood when you cough?" is about the blood, not a cough', () {
    final e = extract(parseTranscript('Doctor: Any blood when you cough?\nPatient: A little.'), lang: Lang.en);
    expect(e.has('hemoptysis'), isTrue);
    expect(e.mentioned('cough'), isFalse);
  });

  test('the patient saying they are a man, or their age, rules out asking about pregnancy', () {
    Extraction read(String t, [Lang lang = Lang.pt]) => extract(parseTranscript(t), lang: lang);
    expect(read('Doente: Sou um homem, tenho dor na barriga.').sex, Sex.male);
    expect(read('Doente: Sou um homem, tenho dor na barriga.').pregnancyPossible, isFalse);
    expect(read('Doente: O meu marido trouxe-me, dói-me a barriga.').sex, isNull);
    expect(read('Doente: Sou uma mulher de 30 anos.').pregnancyPossible, isTrue);
    expect(read('Doente: Tenho 70 anos e dói-me a barriga.').pregnancyPossible, isFalse);
    expect(read("Patient: I'm a man and my stomach hurts.", Lang.en).pregnancyPossible, isFalse);
    expect(read("Patient: I'm a woman, my stomach hurts.", Lang.en).sex, Sex.female);
  });

  test('"já tossiu sangue?" is about the blood', () {
    final e = extract(parseTranscript('Médico: Já tossiu sangue?\nDoente: Sim.'));
    expect(e.has('hemoptysis'), isTrue);
  });

  test('"picada" is a sting only when something stung: on its own it is how a pain feels', () {
    bool sting(String t) => extract(parseTranscript('Doente: $t')).has('allergen');
    expect(sting('Fui picada por uma abelha e tenho a mão inchada.'), isTrue);
    expect(sting('Levei uma picada no braço e está vermelho.'), isTrue);
    expect(sting('Uma vespa picou-me no pescoço.'), isTrue);
    expect(sting('Tenho uma picada de mosquito que inchou muito.'), isTrue);
    expect(sting('Dói-me a barriga, é tipo uma picada.'), isFalse);
    expect(sting('Sinto umas picadas no peito.'), isFalse);
  });

  test('the answers to "man or woman?" and "how old?" are read as sex and age', () {
    final e = extract(parseTranscript('Médico: É homem ou mulher?\nDoente: Sou um homem.\nMédico: Que idade tem?\nDoente: Tenho 26 anos.'));
    expect(e.sex, Sex.male);
    expect(e.age, 26);
    expect(e.pregnancyPossible, isFalse);
    final en = extract(parseTranscript("Doctor: How old are you?\nPatient: I'm 70 years old."), lang: Lang.en);
    expect(en.age, 70);
  });
}
