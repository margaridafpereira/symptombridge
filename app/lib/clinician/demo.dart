import 'package:symptom_engine/symptom_engine.dart';

import '../records/records.dart';
import '../session.dart';
import 'access.dart';

/// Made-up patients for showing the app: a history to browse and pre-visits
/// waiting in the inbox, one of them an emergency. Loading twice changes
/// nothing (fixed health numbers and report ids). Like any pre-visit, the
/// ones waiting meet the language model when the clinician opens them; past
/// visits are snapshots taken with the rules. Loading spends no quota.
void loadDemo(Lang l) {
  // One language at a time: the other language's examples make way, so a
  // patient doesn't end up with every visit twice.
  bool otherLanguage(String? id) => id != null && id.startsWith('demo-') && !id.endsWith('-${l.name}');
  Records.instance.removeReports((r) => otherLanguage(r.id));
  Inbox.instance.removeWhere((i) => otherLanguage(i.reportId));
  final k = _Kit(l);
  final ago = k.ago, intake = k.intake, report = k.report, waiting = k.waiting, man = k.man, woman = k.woman;

  // Who looks after whom: the family doctor sees everyone here; the
  // rheumatologist only the patients referred to her colleague's clinic.
  Patient team(Patient p, List<String> ids) => Records.instance.setCareTeam(p.id, ids);
  final maria = team(Records.instance.findOrCreate(name: 'Maria Santos', healthNumber: '900000001', birthYear: 1958), [familyDoctor.id]);
  final joao = team(Records.instance.findOrCreate(name: 'João Silva', healthNumber: '900000002', birthYear: 1981), [familyDoctor.id]);
  final rita = team(Records.instance.findOrCreate(name: 'Rita Costa', healthNumber: '900000003', birthYear: 1997), [familyDoctor.id]);
  final carlos = team(Records.instance.findOrCreate(name: 'Carlos Mendes', healthNumber: '900000004', birthYear: 1950), [familyDoctor.id]);

  // Maria: pneumonia three weeks ago; today, chest pain with cold sweats.
  report('maria-1', maria, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Tenho tosse há uma semana e febre de 38,2.\nMédico: Tem falta de ar?\nDoente: Não, só me canso um bocadinho.',
    "Doctor: What brings you in?\nPatient: I've had a cough for a week and a fever of 38.2 degrees.\nDoctor: Any shortness of breath?\nPatient: No, I just get a bit tired.",
  ), ago(days: 21),
      assessment: l.pick('Crepitações na base direita. Pneumonia adquirida na comunidade, sem critérios de gravidade.',
          'Crackles at the right base. Community-acquired pneumonia, no severity criteria.'),
      plan: l.pick('Amoxicilina 1 g de 8/8 h durante 7 dias. Reavaliar em 48 h se não melhorar.',
          'Amoxicillin 1 g every 8 h for 7 days. Review in 48 h if not better.'));
  waiting('maria-2', maria, intake(woman, 68, [
    l.pick('Doente: Tenho um aperto no peito que vai para o braço esquerdo.', 'Patient: I have a tightness in my chest that goes down my left arm.'),
    l.pick('Médico: Tem suores?', 'Doctor: Are you sweating?'),
    l.pick('Doente: Sim, suores frios.', 'Patient: Yes, cold sweats.'),
  ]), ago(minutes: 4));

  // João: headaches five months ago and two months ago; now they're back:
  // one complaint in three visits.
  report('joao-0', joao, ReportKind.consultation, l.pick(
    'Médico: O que o traz cá?\nDoente: Tenho dor de cabeça há uma semana.',
    "Doctor: What brings you in?\nPatient: I've had a headache for a week.",
  ), ago(days: 150),
      assessment: l.pick('Exame neurológico normal.', 'Normal neurological examination.'),
      plan: l.pick('Paracetamol em SOS.', 'Paracetamol as needed.'));

  // João: tension headache two months ago; the headache is back.
  report('joao-1', joao, ReportKind.consultation, l.pick(
    'Médico: O que o traz cá?\nDoente: Dói-me a cabeça há dois dias, dos dois lados, tipo aperto.\nMédico: Tem febre?\nDoente: Não.\nMédico: Começou de repente, em segundos?\nDoente: Não, foi aos poucos.',
    "Doctor: What brings you in?\nPatient: I've had a headache for two days, on both sides, like a tight band.\nDoctor: Any fever?\nPatient: No.\nDoctor: Did it start suddenly, within seconds?\nPatient: No, it came on gradually.",
  ), ago(days: 60),
      assessment: l.pick('Exame neurológico normal. Cefaleia de tensão.', 'Normal neurological examination. Tension-type headache.'),
      plan: l.pick('Paracetamol em SOS. Higiene do sono. Voltar se a dor mudar de padrão.',
          'Paracetamol as needed. Sleep hygiene. Come back if the pattern changes.'));
  waiting('joao-2', joao, intake(man, 45, [
    l.pick('Doente: Tenho dor de cabeça outra vez, há três dias, como da outra vez.', "Patient: I have a headache again, for three days, like last time."),
    l.pick('Médico: Começou de repente, em segundos?', 'Doctor: Did it start suddenly, within seconds?'),
    l.pick('Doente: Não.', 'Patient: No.'),
    l.pick('Médico: Tem febre?', 'Doctor: Any fever?'),
    l.pick('Doente: Não.', 'Patient: No.'),
  ]), ago(minutes: 18));

  // Rita: first visit, pain that moved to the lower right.
  waiting('rita-1', rita, intake(woman, 29, [
    l.pick('Doente: Dói-me a barriga desde ontem. Começou à volta do umbigo e agora está em baixo, do lado direito.',
        'Patient: My stomach has hurt since yesterday. It started around my belly button and now it is low down on the right.'),
    l.pick('Médico: Tem vomitado?', 'Doctor: Have you been vomiting?'),
    l.pick('Doente: Sim, duas vezes.', 'Patient: Yes, twice.'),
    l.pick('Médico: Tem febre?', 'Doctor: Any fever?'),
    l.pick('Doente: Um bocadinho, 37,9.', 'Patient: A little, 37.9 degrees.'),
    l.pick('Médico: Pode estar grávida?', 'Doctor: Could you be pregnant?'),
    l.pick('Doente: Não.', 'Patient: No.'),
  ]), ago(minutes: 9));

  // Pedro: back pain down one leg, no red flags: a case for physiotherapy.
  final pedro = team(Records.instance.findOrCreate(name: 'Pedro Alves', healthNumber: '900000005', birthYear: 1984), [familyDoctor.id]);
  waiting('pedro-1', pedro, intake(man, 42, [
    l.pick('Doente: Tenho dor nas costas há duas semanas, desde que carreguei umas caixas. A dor desce pela perna direita.',
        "Patient: I've had back pain for two weeks, since I lifted some boxes. The pain goes down my right leg."),
    l.pick('Médico: Tem tido dificuldade em controlar a urina ou as fezes?', 'Doctor: Any trouble controlling your bladder or bowels?'),
    l.pick('Doente: Não.', 'Patient: No.'),
    l.pick('Médico: Sente dormência entre as pernas ou nas nádegas?', 'Doctor: Any numbness between your legs or in your buttocks?'),
    l.pick('Doente: Não.', 'Patient: No.'),
    l.pick('Médico: Caiu ou magoou-se recentemente?', 'Doctor: Have you had a fall or an injury?'),
    l.pick('Doente: Não.', 'Patient: No.'),
    l.pick('Médico: Tem febre?', 'Doctor: Any fever?'),
    l.pick('Doente: Não.', 'Patient: No.'),
  ]), ago(minutes: 25));

  // Inês: thirteen months of complaints that seem unrelated, one visit at a
  // time (tired and aching, headaches, a rash and a swollen knee, tired
  // again), and now confusion. No single visit is alarming; the story is.
  final ines = team(Records.instance.findOrCreate(name: 'Inês Ferreira', healthNumber: '900000007', birthYear: 1992), [familyDoctor.id, rheumatologist.id]);
  report('ines-1', ines, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Ando muito cansada e com dores no corpo há umas semanas.',
    "Doctor: What brings you in?\nPatient: I've been very tired and aching all over for a few weeks.",
  ), ago(days: 395),
      assessment: l.pick('Exame sem alterações. Provável quadro viral.', 'Normal examination. Probably viral.'),
      plan: l.pick('Repouso; voltar se persistir.', 'Rest; come back if it persists.'));
  report('ines-2', ines, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Tenho dor de cabeça quase todos os dias e tonturas.',
    'Doctor: What brings you in?\nPatient: I have a headache almost every day, and dizziness.',
  ), ago(days: 275),
      assessment: l.pick('Exame neurológico normal. Cefaleia de tensão.', 'Normal neurological examination. Tension-type headache.'),
      plan: l.pick('Paracetamol em SOS.', 'Paracetamol as needed.'));
  report('ines-3', ines, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Apareceram-me manchas vermelhas na pele e dói-me o joelho, está inchado.',
    'Doctor: What brings you in?\nPatient: I have a red rash and my knee hurts, the knee is swollen.',
  ), ago(days: 150),
      assessment: l.pick('Dermatite. Gonalgia.', 'Dermatitis. Knee pain.'),
      plan: l.pick('Creme hidratante; anti-inflamatório tópico.', 'Moisturiser; topical anti-inflammatory.'));
  report('ines-4', ines, ReportKind.consultation, l.pick(
    'Médico: Como tem passado?\nDoente: Continuo muito cansada e com dor de cabeça.',
    "Doctor: How have you been?\nPatient: I'm still very tired and I have a headache.",
  ), ago(days: 60),
      assessment: l.pick('Sem alterações ao exame.', 'Normal examination.'),
      plan: l.pick('Análises de rotina.', 'Routine blood tests.'));
  waiting('ines-5', ines, intake(woman, 34, [
    l.pick('Doente: Tenho andado confusa, esqueço-me das coisas, e continuo com dor de cabeça e muito cansada.',
        "Patient: I've been confused, I keep forgetting things, and I still have a headache and I'm very tired."),
  ]), ago(minutes: 12));

  // Sara: stomach pain and diarrhoea that keep coming back, and now weight
  // loss: three visits to browse, the pattern in her history.
  final sara = team(Records.instance.findOrCreate(name: 'Sara Lopes', healthNumber: '900000008', birthYear: 1998), [familyDoctor.id]);
  report('sara-1', sara, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Tenho dor de barriga e diarreia há duas semanas.',
    "Doctor: What brings you in?\nPatient: I've had stomach pain and diarrhoea for two weeks.",
  ), ago(days: 300),
      assessment: l.pick('Provável gastroenterite.', 'Probably gastroenteritis.'),
      plan: l.pick('Hidratação; reavaliar se persistir.', 'Fluids; review if it persists.'));
  report('sara-2', sara, ReportKind.consultation, l.pick(
    'Médico: O que a traz cá?\nDoente: Voltei a ter dor de barriga e diarreia.',
    'Doctor: What brings you in?\nPatient: The stomach pain and diarrhoea are back.',
  ), ago(days: 180),
      assessment: l.pick('Provável síndrome do intestino irritável.', 'Probably irritable bowel syndrome.'),
      plan: l.pick('Dieta e probiótico.', 'Diet and a probiotic.'));
  report('sara-3', sara, ReportKind.consultation, l.pick(
    'Médico: Como tem passado?\nDoente: Continuo com dor de barriga e diarreia, e perdi peso.',
    "Doctor: How have you been?\nPatient: I still have stomach pain and diarrhoea, and I've lost weight.",
  ), ago(days: 45),
      assessment: l.pick('Sem alterações ao exame.', 'Normal examination.'),
      plan: l.pick('Análises de rotina.', 'Routine blood tests.'));

  // Carlos: two visits, nothing waiting: a history to browse.
  report('carlos-1', carlos, ReportKind.consultation, l.pick(
    'Médico: O que o traz cá?\nDoente: Tenho falta de ar quando subo escadas e as pernas inchadas ao fim do dia.\nMédico: Tem falta de ar deitado?\nDoente: Às vezes tenho de dormir com duas almofadas.',
    "Doctor: What brings you in?\nPatient: I get short of breath going up stairs and my legs are swollen by the evening.\nDoctor: Are you short of breath lying down?\nPatient: Sometimes I need two pillows to sleep.",
  ), ago(days: 90),
      assessment: l.pick('Edemas maleolares bilaterais. Suspeita de insuficiência cardíaca.', 'Bilateral ankle oedema. Suspected heart failure.'),
      plan: l.pick('NT-proBNP e ecocardiograma. Furosemida 40 mg/dia.', 'NT-proBNP and echocardiogram. Furosemide 40 mg daily.'));
  report('carlos-2', carlos, ReportKind.consultation, l.pick(
    'Médico: Como tem passado?\nDoente: Estou melhor da falta de ar e as pernas já não incham tanto.',
    "Doctor: How have you been?\nPatient: My breathing is better and my legs don't swell as much.",
  ), ago(days: 30),
      assessment: l.pick('Melhoria clínica. Ecocardiograma: FEVE 40%.', 'Clinically better. Echocardiogram: LVEF 40%.'),
      plan: l.pick('Manter terapêutica. Consulta de cardiologia.', 'Same treatment. Cardiology referral.'));

  // Extra examples already added keep their place, in the new language.
  for (final e in _extras) {
    if (_onFile(e.healthNumber)) e.load(k);
  }
}

/// Adds [count] made-up patients not on file yet, from a varied list:
/// emergencies, urgent cases, simple ones, physiotherapy, another pattern
/// over time. Returns their names; empty when every one is already here.
List<String> loadMoreExamples(Lang l, {int count = 3}) {
  final k = _Kit(l);
  final added = <String>[];
  for (final e in _extras) {
    if (added.length == count) break;
    if (_onFile(e.healthNumber)) continue;
    e.load(k);
    added.add(e.name);
  }
  return added;
}

bool _onFile(String healthNumber) => Records.instance.patients.any((p) => p.healthNumber == healthNumber);

/// What every example needs: dates in the past, transcripts as the app
/// writes them, and reports and pre-visits with ids that say "demo" and the
/// language, so switching language swaps them.
class _Kit {
  _Kit(this.l);
  final Lang l;
  final now = DateTime.now();

  DateTime ago({int days = 0, int minutes = 0}) => now.subtract(Duration(days: days, minutes: minutes));

  String get man => l.pick('Sou um homem.', "I'm a man.");
  String get woman => l.pick('Sou uma mulher.', "I'm a woman.");

  /// A pre-visit transcript as the app would have written it.
  String intake(String sex, int age, List<String> lines) => [
        '${l.pick('Médico', 'Doctor')}: ${l.pick('Olá. Antes de começarmos: é homem ou mulher?', 'Hello. Before we start: are you a man or a woman?')}',
        '${l.pick('Doente', 'Patient')}: $sex',
        '${l.pick('Médico', 'Doctor')}: ${l.pick('Que idade tem?', 'How old are you?')}',
        '${l.pick('Doente', 'Patient')}: ${l.pick('Tenho $age anos.', "I'm $age years old.")}',
        '${l.pick('Médico', 'Doctor')}: ${l.pick('Obrigado. O que o traz cá hoje? Conte-me com as suas palavras.', 'Thank you. What brings you in today? Tell me in your own words.')}',
        ...lines,
      ].join('\n');

  ClinicalReport report(String id, Patient p, ReportKind kind, String transcript, DateTime at,
      {String assessment = '', String plan = ''}) {
    final s = Session(lang: l, rulesOnly: true)..load(transcript);
    final r = ClinicalReport.fromSession(s, id: 'demo-$id-${l.name}', patientId: p.id, kind: kind, at: at, assessment: assessment, plan: plan);
    s.dispose();
    Records.instance.saveReport(r);
    return r;
  }

  void waiting(String id, Patient p, String transcript, DateTime at) {
    final reportId = 'demo-$id-${l.name}';
    if (Inbox.instance.items.any((i) => i.reportId == reportId)) return;
    final s = Session(lang: l, rulesOnly: true)..load(transcript);
    Records.instance.saveReport(ClinicalReport.fromSession(s, id: reportId, patientId: p.id, kind: ReportKind.preVisit, at: at));
    Inbox.instance.add(SentIntake(s, at, patient: p, reportId: reportId));
  }

  /// A patient whose only record is a pre-visit waiting now.
  void simple(String id, String name, String number, int born, {required bool female, required int minutesAgo, required String pt, required String en}) {
    final p = Records.instance.setCareTeam(Records.instance.findOrCreate(name: name, healthNumber: number, birthYear: born).id, [familyDoctor.id]);
    waiting(id, p, intake(female ? woman : man, now.year - born, [l.pick('Doente: $pt', 'Patient: $en')]), ago(minutes: minutesAgo));
  }
}

class _Extra {
  const _Extra(this.name, this.healthNumber, this.load);
  final String name, healthNumber;
  final void Function(_Kit k) load;
}

/// In the order "Fill with examples" adds them, three at a time.
final _extras = <_Extra>[
  _Extra('Tiago Neves', '900000011', (k) => k.simple('tiago', 'Tiago Neves', '900000011', 1970, female: false, minutesAgo: 6,
      pt: 'Tenho um aperto no peito quando subo escadas. Passa quando paro.',
      en: 'I get chest tightness when I climb the stairs. It goes away when I stop.')),
  _Extra('Beatriz Sousa', '900000014', (k) => k.simple('beatriz', 'Beatriz Sousa', '900000014', 1999, female: true, minutesAgo: 22,
      pt: 'Arde quando urino e tenho urinado muitas vezes desde ontem.',
      en: "It burns when I pee and I've been peeing a lot since yesterday.")),
  _Extra('Carla Mota', '900000017', (k) {
    final l = k.l;
    final p = Records.instance.setCareTeam(
        Records.instance.findOrCreate(name: 'Carla Mota', healthNumber: '900000017', birthYear: 1980).id, [familyDoctor.id]);
    k.report('carla-1', p, ReportKind.consultation, l.pick(
      'Médico: O que a traz cá?\nDoente: Sinto o coração acelerado e ando ansiosa.',
      "Doctor: What brings you in?\nPatient: My heart races and I've been anxious.",
    ), k.ago(days: 200),
        assessment: l.pick('ECG normal. Provável ansiedade.', 'Normal ECG. Probably anxiety.'),
        plan: l.pick('Técnicas de relaxamento.', 'Relaxation techniques.'));
    k.report('carla-2', p, ReportKind.consultation, l.pick(
      'Médico: Como tem passado?\nDoente: Voltei a sentir o coração acelerado.',
      'Doctor: How have you been?\nPatient: My heart is racing again.',
    ), k.ago(days: 90),
        assessment: l.pick('ECG normal.', 'Normal ECG.'),
        plan: l.pick('Reavaliar se persistir.', 'Review if it persists.'));
    k.waiting('carla-3', p, k.intake(k.woman, 46, [
      l.pick('Doente: Continuo com o coração acelerado, às vezes com tonturas.', 'Patient: My heart still races, sometimes with dizziness.'),
    ]), k.ago(minutes: 30));
  }),
  _Extra('Ricardo Faria', '900000018', (k) => k.simple('ricardo', 'Ricardo Faria', '900000018', 1973, female: false, minutesAgo: 15,
      pt: 'Tenho dor nas costas há um mês, perdi peso e já tive um cancro.',
      en: "I've had back pain for a month, I've lost weight and I've had cancer before.")),
  _Extra('Diogo Marques', '900000013', (k) => k.simple('diogo', 'Diogo Marques', '900000013', 2006, female: false, minutesAgo: 40,
      pt: 'Tenho dor de garganta, tosse e febre de 38 desde ontem.',
      en: "I've had a sore throat, a cough and a fever of 38 degrees since yesterday.")),
  _Extra('Luísa Pinto', '900000015', (k) => k.simple('luisa', 'Luísa Pinto', '900000015', 1961, female: true, minutesAgo: 50,
      pt: 'Doem-me os joelhos há meses, sobretudo ao fim do dia.',
      en: 'My knees ache, and have for months, mostly by the end of the day.')),
  _Extra('Helena Rocha', '900000012', (k) => k.simple('helena', 'Helena Rocha', '900000012', 1954, female: true, minutesAgo: 8,
      pt: 'Tenho falta de ar quando me deito e as pernas inchadas.',
      en: "I get short of breath lying down and my legs are swollen.")),
  _Extra('Miguel Teixeira', '900000016', (k) => k.simple('miguel', 'Miguel Teixeira', '900000016', 1988, female: false, minutesAgo: 35,
      pt: 'Tenho dor no pescoço há duas semanas, de estar ao computador.',
      en: "I've had neck pain for two weeks, from working at the computer.")),
];

/// Whether this browser holds the demo examples, in any language.
bool demoLoaded() => Records.instance.patients.any((p) => Records.instance.reportsFor(p.id).any((r) => r.id.startsWith('demo-')));
