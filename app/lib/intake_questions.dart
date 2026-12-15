import 'package:symptom_engine/symptom_engine.dart';

/// Every sentence the app itself says to a patient. Kept free of Flutter so
/// the voice allowlist test can list them: the Worker only reads these out
/// loud, nothing else.
String openingQuestion(Lang l) =>
    l.pick('Olá. O que o traz cá hoje? Conte-me com as suas palavras.', 'Hello. What brings you in today? Tell me in your own words.');

/// Asked before anything else, so the questions fit the patient (no
/// pregnancy question for a man or a 70-year-old).
String sexQuestion(Lang l) => l.pick('Olá. Antes de começarmos: é homem ou mulher?', 'Hello. Before we start: are you a man or a woman?');

String ageQuestion(Lang l) => l.pick('Que idade tem?', 'How old are you?');

/// The opening question once the patient has said who they are. Portuguese
/// agrees with the patient ("o traz" / "a traz"), and stays neutral when they
/// didn't say.
String complaintQuestion(Lang l, {Sex? sex}) => l.pick(
    switch (sex) {
      Sex.male => 'Obrigado. O que o traz cá hoje? Conte-me com as suas palavras.',
      Sex.female => 'Obrigado. O que a traz cá hoje? Conte-me com as suas palavras.',
      null => 'Obrigado. Qual é o motivo da sua vinda hoje? Conte-me com as suas palavras.',
    },
    'Thank you. What brings you in today? Tell me in your own words.');

/// When the complaint said nothing the engine recognises ("dor do lado direito").
String clarifyQuestion(Lang l) => l.pick(
    'Pode explicar um pouco melhor? Onde sente e o que sente: por exemplo, dor na barriga, no peito, nas costas ou na cabeça.',
    'Could you tell me a bit more? Where do you feel it and what is it like: for example, pain in your belly, chest, back or head.');

/// The buttons for [sexQuestion]: the label and the sentence it adds to the
/// conversation, in the words the engine reads.
List<(String, String)> sexChoices(Lang l) => [
      (l.pick('Homem', 'Man'), l.pick('Sou um homem.', "I'm a man.")),
      (l.pick('Mulher', 'Woman'), l.pick('Sou uma mulher.', "I'm a woman.")),
      (l.pick('Prefiro não dizer', "I'd rather not say"), l.pick('Prefiro não dizer.', "I'd rather not say.")),
    ];

/// "26" on its own becomes "Tenho 26 anos.", which the engine reads as an age.
String ageAnswer(String text, Lang l) {
  final n = int.tryParse(text.trim());
  if (n == null || n < 0 || n > 120) return text;
  return l.pick('Tenho $n anos.', "I'm $n years old.");
}

String durationQuestion(Lang l) => l.pick('Há quanto tempo começou?', 'How long ago did it start?');

String severityQuestion(Lang l) => l.pick('De 0 a 10, quanto lhe dói?', 'From 0 to 10, how bad is the pain?');

String emergencyMessage(Lang l) => l.pick('Por favor, avise já um profissional de saúde. Se estiver em casa, ligue 112.',
    'Please tell a healthcare professional now. If you are at home, call 112.');

String thanksMessage(Lang l, {Sex? sex}) => l.pick(
    switch (sex) {
      Sex.male => 'Obrigado. O médico vai ver as suas respostas antes de o chamar.',
      Sex.female => 'Obrigado. O médico vai ver as suas respostas antes de a chamar.',
      null => 'Obrigado. O médico vai ver as suas respostas antes de chamar por si.',
    },
    'Thank you. The doctor will read your answers before calling you in.');

/// What the Worker may turn into speech, per language.
List<String> spokenTexts(Lang l) => {
      openingQuestion(l),
      sexQuestion(l),
      ageQuestion(l),
      for (final s in [...Sex.values, null]) ...[complaintQuestion(l, sex: s), thanksMessage(l, sex: s)],
      clarifyQuestion(l),
      durationQuestion(l),
      severityQuestion(l),
      emergencyMessage(l),
      for (final c in concepts)
        for (final s in Sex.values) ?c.ask(l, sex: s),
    }.toList()
      ..sort();
