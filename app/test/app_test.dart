import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:symptom_engine/symptom_engine.dart' show Lang, Sex, conceptsById;
import 'package:symptombridge/intake_questions.dart';
import 'package:symptombridge/clinician/access.dart';
import 'package:symptombridge/clinician/clinician_screens.dart';
import 'package:symptombridge/clinician/demo.dart';
import 'package:symptombridge/records/audit.dart';
import 'package:symptombridge/lang.dart';
import 'package:symptombridge/main.dart';
import 'package:symptombridge/records/fhir.dart';
import 'package:symptombridge/records/files_stub.dart' as files;
import 'package:symptombridge/records/records.dart';
import 'package:symptombridge/records/records_screens.dart';
import 'package:symptombridge/screens/consult_screen.dart';
import 'package:symptombridge/screens/intake_screen.dart';
import 'package:symptombridge/session.dart';
import 'package:symptombridge/theme.dart';

Future<void> phone(WidgetTester tester, Widget home, {Size size = const Size(1080, 2400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(LangScope(child: MaterialApp(theme: buildTheme(), home: home)));
}

/// The pre-visit's first two questions: man or woman, then age.
Future<void> introduce(WidgetTester tester, {String sex = 'Mulher', String age = '40'}) async {
  await tester.tap(find.widgetWithText(FilledButton, sex).hitTestable());
  await tester.pump();
  await tester.enterText(find.byType(TextField), age);
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pump();
}

void main() {
  setUp(() {
    appLang.value = Lang.pt;
    ClinicianAccess.instance.signOut();
    Inbox.instance.clear();
    Records.instance.reset();
    Audit.instance.reset();
  });

  testWidgets("the patient's home has no way into the clinician's screen without the code", (tester) async {
    await phone(tester, const SymptomBridgeApp());
    expect(find.text('Começar a pré-consulta'), findsOneWidget);
    expect(find.text('Nova consulta'), findsNothing);

    await tester.tap(find.text('Área do profissional de saúde'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0000');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Código errado.'), findsOneWidget);
    expect(find.text('Nova consulta'), findsNothing);
  });

  testWidgets('the demo button signs the clinician in with one tap', (tester) async {
    await phone(tester, const SymptomBridgeApp());
    await tester.tap(find.text('Área do profissional de saúde'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Demonstração: entrar como').first);
    await tester.pumpAndSettle();
    expect(find.text('Nova consulta'), findsOneWidget);
  });

  testWidgets('signing out leaves the clinician area for the home screen, even when the demo opened straight into it', (tester) async {
    ClinicianAccess.instance.signInAs(familyDoctor);
    // As with ?demo: the clinician area is the first and only screen.
    await phone(tester, const ClinicianHome());
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    expect(ClinicianAccess.instance.signedIn, isFalse);
    expect(find.text('Começar a pré-consulta'), findsOneWidget);
    expect(find.text('Nova consulta'), findsNothing);
  });

  testWidgets('consultation: a cardiac story raises the red flag on the clinician panel', (tester) async {
    final session = Session();
    // Tall enough for the whole panel: the patient's story now sits above the hypotheses.
    await phone(tester, ConsultScreen(session: session), size: const Size(2400, 6000));
    session.load('Doente: Tenho um aperto no peito que vai para o braço esquerdo.\nMédico: Tem suores?\nDoente: Sim, suores frios.');
    await tester.pump();
    expect(find.text('Possível síndrome coronária aguda'), findsOneWidget);
    expect(find.text('EMERGENTE'), findsOneWidget);
    expect(find.text('Síndrome coronária aguda'), findsOneWidget);
  });

  testWidgets('consultation: tests for each hypothesis, usual treatment only when nothing is an emergency', (tester) async {
    final simple = Session();
    await phone(tester, ConsultScreen(session: simple), size: const Size(2400, 6000));
    simple.load('Doente: Tenho dor de cabeça dos dois lados, tipo aperto, há dois dias.\nMédico: Tem febre?\nDoente: Não.');
    await tester.pump();
    expect(find.textContaining('Tratamento habitual', findRichText: true), findsWidgets);
    expect(find.textContaining('Pedir primeiro', findRichText: true), findsWidgets);
    expect(find.text('A história do doente'), findsOneWidget);

    final cardiac = Session();
    // Tall enough that the whole panel is built, red flag card included.
    await phone(tester, ConsultScreen(key: UniqueKey(), session: cardiac), size: const Size(2400, 8000));
    cardiac.load('Doente: Tenho um aperto no peito que vai para o braço esquerdo.\nMédico: Tem suores?\nDoente: Sim, suores frios.');
    await tester.pump();
    expect(find.textContaining('ECG de 12 derivações', findRichText: true), findsOneWidget);
    expect(find.textContaining('Tratamento habitual', findRichText: true), findsNothing, reason: 'an emergency: no usual treatment');
  });

  testWidgets('consultation: tapping a suggested question puts it in the conversation', (tester) async {
    final session = Session();
    await phone(tester, ConsultScreen(session: session), size: const Size(2400, 1600));
    session.load('Doente: Tenho dor de cabeça.');
    await tester.pump();
    final ask = find.widgetWithText(ActionChip, 'Começou de repente, em segundos?');
    expect(ask, findsWidgets);
    await tester.ensureVisible(ask.first);
    await tester.tap(ask.first);
    await tester.pump();
    expect(session.turns.last.text, 'Começou de repente, em segundos?');
  });

  testWidgets('pre-visit: chest pain asks the safety question first, and an emergency tells the patient what to do, not why',
      (tester) async {
    await phone(tester, const IntakeScreen());
    expect(find.text('Olá. Antes de começarmos: é homem ou mulher?'), findsOneWidget);
    await introduce(tester);
    expect(find.text('Obrigado. O que a traz cá hoje? Conte-me com as suas palavras.'), findsOneWidget,
        reason: 'worded for a woman');
    await tester.enterText(find.byType(TextField), 'Tenho um aperto no peito.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.text('A dor vai para o braço, maxilar ou pescoço?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sim'));
    await tester.pump();
    expect(find.textContaining('avise já um profissional de saúde'), findsOneWidget);
    // The patient never sees the clinician's wording.
    expect(find.textContaining('coronária'), findsNothing);
  });

  testWidgets('pre-visit: a man with abdominal pain is not asked whether he could be pregnant', (tester) async {
    await phone(tester, const IntakeScreen());
    await introduce(tester, sex: 'Homem', age: '26');
    await tester.enterText(find.byType(TextField), 'Tenho dor de barriga.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    for (var i = 0; i < 6 && find.text('Enviar ao médico').evaluate().isEmpty; i++) {
      expect(find.text('Pode estar grávida?'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Não.');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
    }
    expect(find.text('Pode estar grávida?'), findsNothing);
  });

  testWidgets('a sent pre-visit reaches the clinician only, after the code', (tester) async {
    await phone(tester, const SymptomBridgeApp());
    await tester.tap(find.text('Começar a pré-consulta'));
    await tester.pumpAndSettle();
    await introduce(tester);
    await tester.enterText(find.byType(TextField), 'Tenho tosse e o nariz entupido.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.tap(find.text('Terminar e enviar ao médico'));
    await tester.pumpAndSettle();
    expect(find.text('Para o médico saber quem é'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Nome'), 'Ana Teste');
    await tester.enterText(find.widgetWithText(TextField, 'N.º de utente (opcional)'), '123456789');
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('As suas respostas foram enviadas ao médico.'), findsOneWidget);
    expect(find.textContaining('Constipação'), findsNothing, reason: 'the patient sees nothing clinical');

    await tester.tap(find.text('Voltar ao início'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Área do profissional de saúde'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ClinicianAccess.demoCode);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Pré-consultas recebidas'), findsOneWidget);
    await tester.tap(find.textContaining('Ana Teste · Tosse'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Painel do médico'));
    await tester.pumpAndSettle();
    expect(find.text('Constipação'), findsOneWidget);
    expect(find.textContaining('Ana Teste · primeira vez'), findsOneWidget);

    // The pre-visit is already in her history.
    final ana = Records.instance.patients.single;
    expect(ana.healthNumber, '123456789');
    expect(Records.instance.reportsFor(ana.id).single.kind, ReportKind.preVisit);
  });

  testWidgets('consultation: the clinician writes the report and it goes into the patient history', (tester) async {
    final ana = Records.instance.findOrCreate(name: 'Ana Teste', healthNumber: '123456789', birthYear: 1990);
    final session = Session();
    await phone(tester, ConsultScreen(session: session, patient: ana), size: const Size(2400, 1600));
    session.load('Doente: Tenho um aperto no peito que vai para o braço esquerdo.\nMédico: Tem suores?\nDoente: Sim, suores frios.');
    await tester.pump();
    await tester.tap(find.byTooltip('Relatório clínico'));
    await tester.pumpAndSettle();
    expect(find.textContaining('EMERGENTE  Possível síndrome coronária aguda', findRichText: true), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Guardar no histórico'), 300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.widgetWithText(TextField, 'Exame objetivo, diagnóstico de trabalho…'), 'ECG com supra de ST.');
    await tester.enterText(find.widgetWithText(TextField, 'Exames pedidos, tratamento, reavaliação…'), 'Via verde coronária.');
    await tester.tap(find.text('Guardar no histórico'));
    await tester.pumpAndSettle();

    expect(find.text('Histórico'), findsOneWidget);
    final saved = Records.instance.reportsFor(ana.id).single;
    expect(saved.kind, ReportKind.consultation);
    expect(saved.assessment, 'ECG com supra de ST.');
    expect(saved.emergency, isTrue);
    expect(saved.toText(ana), contains('Via verde coronária.'));
    expect(saved.toText(ana), contains('N.º utente 123456789'));
  });

  test('history: the same health number is the same patient, and reports survive a round trip', () {
    final a = Records.instance.findOrCreate(name: 'Ana Teste', healthNumber: '123456789');
    expect(Records.instance.findOrCreate(name: 'Ana T.', healthNumber: '123456789').id, a.id);
    expect(Records.instance.findOrCreate(name: 'ana  teste').id, isNot(a.id), reason: 'no number: matched by name and year only');
    final session = Session()..load('Doente: Tenho tosse e febre de 38,5.');
    final r = ClinicalReport.fromSession(session, patientId: a.id, kind: ReportKind.consultation, plan: 'Reavaliar.');
    final back = ClinicalReport.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    expect(back.toText(a), r.toText(a));
    session.dispose();
  });

  test('history: an exported file imports into another browser without overwriting what is there', () {
    final ana = Records.instance.findOrCreate(name: 'Ana Teste', healthNumber: '123456789', birthYear: 1990);
    final session = Session()..load('Doente: Tenho tosse e febre de 38,5.');
    final r1 = ClinicalReport.fromSession(session, patientId: ana.id, kind: ReportKind.consultation, plan: 'Reavaliar.');
    Records.instance.saveReport(r1);
    final file = Records.instance.exportJson();

    // Another browser: the same patient already on file under another id.
    Records.instance.reset();
    final local = Records.instance.findOrCreate(name: 'Ana T.', healthNumber: '123456789');
    final n = Records.instance.importJson(file);
    expect(n, (patients: 0, reports: 1), reason: 'matched by health number, so no second Ana');
    expect(Records.instance.patients.single.id, local.id);
    expect(Records.instance.reportsFor(local.id).single.plan, 'Reavaliar.');

    expect(Records.instance.importJson(file), (patients: 0, reports: 0), reason: 'importing twice adds nothing');
    expect(() => Records.instance.importJson('{"hello": 1}'), throwsFormatException);
    expect(() => Records.instance.importJson('not json'), throwsFormatException);
    session.dispose();
  });

  test('report: the printable page escapes what was typed', () {
    final p = Records.instance.findOrCreate(name: 'Ana <script>');
    final session = Session()..load('Doente: Tenho tosse.');
    final r = ClinicalReport.fromSession(session, patientId: p.id, kind: ReportKind.consultation, plan: 'a < b & c');
    final html = r.toHtml(p);
    expect(html, contains('Ana &lt;script&gt;'));
    expect(html, contains('a &lt; b &amp; c'));
    expect(html, isNot(contains('Ana <script>')));
    session.dispose();
  });

  testWidgets('history: a saved report prints, and the patient list exports and imports', (tester) async {
    final ana = Records.instance.findOrCreate(name: 'Ana Teste', healthNumber: '123456789');
    final session = Session()..load('Doente: Tenho tosse.');
    final r = ClinicalReport.fromSession(session, patientId: ana.id, kind: ReportKind.consultation, plan: 'Reavaliar.');
    Records.instance.saveReport(r);

    await phone(tester, ReportView(reportId: r.id, patientId: ana.id), size: const Size(2400, 1600));
    await tester.tap(find.byTooltip('Imprimir ou guardar em PDF'));
    await tester.pump();
    expect(files.lastPrinted, contains('Reavaliar.'));

    ClinicianAccess.instance.signIn(ClinicianAccess.demoCode);
    await phone(tester, const PatientsScreen(), size: const Size(2400, 1600));
    await tester.tap(find.byTooltip('Exportar histórico (JSON)'));
    await tester.pump();
    expect(files.lastDownload!.name, startsWith('symptombridge-historico-'));

    Records.instance.reset();
    files.nextPickedFile = files.lastDownload!.text;
    await tester.tap(find.byTooltip('Importar histórico (JSON)'));
    await tester.pumpAndSettle();
    expect(find.text('Importados 1 doente(s) e 1 registo(s).'), findsOneWidget);
    expect(find.text('Ana Teste'), findsOneWidget);
    session.dispose();
  });

  testWidgets('pre-visit: a complaint the rules do not recognise still gets follow-up questions', (tester) async {
    await phone(tester, const IntakeScreen());
    await introduce(tester, sex: 'Homem', age: '45');
    await tester.enterText(find.byType(TextField), 'dor do lado direito');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.textContaining('Pode explicar um pouco melhor?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Dói-me a barriga, em baixo.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.text('Enviar ao médico'), findsNothing, reason: 'it keeps asking');
    expect(find.text('Tem vomitado?'), findsOneWidget, reason: 'now a belly pain: its safety questions');
  });

  testWidgets('pre-visit demo: a made-up patient answers by herself, and her details fill the dialog', (tester) async {
    await phone(tester, const IntakeScreen());
    await tester.tap(find.textContaining('Demonstração: ver um doente fictício'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dor de barriga'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 20 && find.text('Enviar ao médico').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Obrigado. O médico vai ver as suas respostas antes de a chamar.'), findsOneWidget);
    await tester.tap(find.text('Enviar ao médico'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Rita Costa'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    final rita = Records.instance.patients.single;
    expect(rita.healthNumber, '900000003');
    final said = Records.instance.reportsFor(rita.id).single.transcript;
    expect(said, contains('Começou à volta do umbigo'));
    expect(said, contains('Pode estar grávida?'), reason: 'a woman of 29');
  });

  test('pre-visit: the complaint question agrees with the patient, and is neutral if they did not say', () {
    expect(complaintQuestion(Lang.pt, sex: Sex.male), contains('O que o traz'));
    expect(complaintQuestion(Lang.pt, sex: Sex.female), contains('O que a traz'));
    expect(complaintQuestion(Lang.pt), isNot(matches(RegExp(r'\b[oa] traz'))));
  });

  test('report: tests to consider are kept with it, and no usual treatment in an emergency', () {
    final p = Records.instance.findOrCreate(name: 'Ana Teste');
    final simple = Session(rulesOnly: true)..load('Doente: Tenho dor de cabeça dos dois lados, tipo aperto.');
    final r = ClinicalReport.fromSession(simple, patientId: p.id, kind: ReportKind.consultation);
    expect(r.tests, isNotEmpty);
    expect(r.treatment, isNotEmpty);
    expect(r.toText(p), contains('Exames a considerar'));
    final back = ClinicalReport.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    expect(back.treatment, r.treatment);

    final cardiac = Session(rulesOnly: true)..load('Doente: Tenho um aperto no peito que vai para o braço esquerdo e suores frios.');
    final c = ClinicalReport.fromSession(cardiac, patientId: p.id, kind: ReportKind.consultation);
    expect(c.tests, contains('ECG de 12 derivações nos primeiros 10 minutos'));
    expect(c.treatment, isEmpty);
    simple.dispose();
    cardiac.dispose();
  });

  test('inbox: pre-visits waiting survive a page reload', () {
    loadDemo(Lang.pt);
    expect(Inbox.instance.items.length, 5);
    Inbox.instance.reloadForTest();
    final again = Inbox.instance.items;
    expect(again.length, 5);
    expect(again.first.emergency, isTrue);
    expect(again.first.patient?.name, 'Maria Santos');
    Inbox.instance.remove(again.last);
    Inbox.instance.reloadForTest();
    expect(Inbox.instance.items.length, 4, reason: 'archiving is kept too');
  });

  test('back pain: a physiotherapy case gets exercise, cauda equina gets an emergency and no exercise', () {
    final p = Records.instance.findOrCreate(name: 'Pedro Alves');
    final simple = Session(rulesOnly: true)
      ..load('Doente: Tenho dor nas costas que desce pela perna direita.\nMédico: Tem tido dificuldade em controlar a urina ou as fezes?\nDoente: Não.');
    final r = ClinicalReport.fromSession(simple, patientId: p.id, kind: ReportKind.consultation);
    expect(r.hypotheses.first, 'Ciática (radiculopatia lombar)');
    expect(r.treatment.join(' '), contains('fisioterapia digital'));
    expect(r.redFlags, isEmpty);

    final ce = Session(rulesOnly: true)..load('Doente: Tenho dor lombar e hoje não consigo urinar. Sinto dormência entre as pernas.');
    final c = ClinicalReport.fromSession(ce, patientId: p.id, kind: ReportKind.consultation);
    expect(c.emergency, isTrue);
    expect(c.redFlags.first.label, 'Possível síndrome da cauda equina');
    expect(c.treatment, isEmpty, reason: 'no exercise programme in an emergency');
    simple.dispose();
    ce.dispose();
  });

  test('FHIR: a report exports as a document Bundle with SNOMED-coded findings, flags and provisional hypotheses', () {
    final p = Records.instance.findOrCreate(name: 'Maria Santos', healthNumber: '900000001', birthYear: 1958);
    final s = Session(rulesOnly: true)
      ..load('Doente: Tenho um aperto no peito que vai para o braço esquerdo.\nMédico: Tem febre?\nDoente: Não.');
    final r = ClinicalReport.fromSession(s, patientId: p.id, kind: ReportKind.consultation, plan: 'ECG <já>.');
    final back = ClinicalReport.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>);
    final bundle = jsonDecode(reportToFhir(back, p)) as Map<String, dynamic>;

    expect(bundle['resourceType'], 'Bundle');
    expect(bundle['type'], 'document');
    final resources = [for (final e in bundle['entry'] as List) (e as Map)['resource'] as Map];
    expect(resources.first['resourceType'], 'Composition', reason: 'a document Bundle starts with its Composition');
    for (final e in bundle['entry'] as List) {
      expect((e as Map)['fullUrl'], matches(RegExp(r'^urn:uuid:[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    }
    final patient = resources.firstWhere((x) => x['resourceType'] == 'Patient');
    expect(patient['birthDate'], '1958');

    final observations = resources.where((x) => x['resourceType'] == 'Observation').toList();
    final chest = observations.firstWhere((o) => (o['code'] as Map)['text'] == 'Dor no peito');
    expect(((chest['code'] as Map)['coding'] as List).first['system'], 'http://snomed.info/sct');
    expect(((chest['valueCodeableConcept'] as Map)['coding'] as List).first['code'], '52101004', reason: 'present');
    final fever = observations.firstWhere((o) => (o['code'] as Map)['text'] == 'Febre');
    expect(((fever['valueCodeableConcept'] as Map)['coding'] as List).first['code'], '2667000', reason: 'absent');

    expect(resources.where((x) => x['resourceType'] == 'Flag'), isNotEmpty);
    final condition = resources.firstWhere((x) => x['resourceType'] == 'Condition');
    expect(((condition['verificationStatus'] as Map)['coding'] as List).first['code'], 'provisional');
    expect(reportToFhir(back, p), contains('ECG &lt;já&gt;.'), reason: 'narrative XHTML is escaped');
    s.dispose();
  });

  test('demo: Inês, thirteen months of scattered complaints, raises a pattern over time', () {
    loadDemo(Lang.pt);
    final ines = Records.instance.patients.firstWhere((p) => p.name == 'Inês Ferreira');
    final alert = Records.instance.patternFor(ines.id);
    expect(alert, isNotNull);
    expect(alert!.visits, 5);
    expect(alert.systems.length, greaterThanOrEqualTo(3));
    expect(alert.recurring.map((c) => c.id), containsAll(['fatigue', 'headache']));
    final carlos = Records.instance.patients.firstWhere((p) => p.name == 'Carlos Mendes');
    expect(Records.instance.patternFor(carlos.id), isNull, reason: 'two visits for one problem is not a pattern');
  });

  test('demo: loading it in another language replaces the examples instead of doubling them', () {
    loadDemo(Lang.pt);
    loadDemo(Lang.en);
    final maria = Records.instance.patients.firstWhere((p) => p.name == 'Maria Santos');
    expect(Records.instance.reportsFor(maria.id).length, 2, reason: 'one past visit and one pre-visit, in English only');
    expect(Records.instance.reportsFor(maria.id).every((r) => r.lang == Lang.en), isTrue);
    expect(Inbox.instance.items.length, 5);
    final withPattern = [for (final p in Records.instance.patients) if (Records.instance.patternFor(p.id) != null) p.name];
    expect(withPattern.toSet(), {'Inês Ferreira', 'João Silva', 'Sara Lopes'}, reason: 'only the patients whose story calls for it');
  });

  test('more examples: three new patients each time, every one with something found, until the list runs out', () {
    loadDemo(Lang.pt);
    final before = Records.instance.patients.length;
    final first = loadMoreExamples(Lang.pt);
    final second = loadMoreExamples(Lang.pt);
    expect(first.length, 3);
    expect(second.toSet().intersection(first.toSet()), isEmpty, reason: 'different each time');
    final third = loadMoreExamples(Lang.pt);
    expect(loadMoreExamples(Lang.pt), isEmpty, reason: 'eight extras, then none left');
    expect(Records.instance.patients.length, before + first.length + second.length + third.length);
    for (final l in Lang.values) {
      loadDemo(l);
      for (final p in Records.instance.patients) {
        expect(Records.instance.reportsFor(p.id).any((r) => r.complaints.isNotEmpty), isTrue, reason: '${p.name} (${l.name}): nothing recognised');
      }
    }
    final carla = Records.instance.patients.firstWhere((p) => p.name == 'Carla Mota');
    expect(Records.instance.patternFor(carla.id), isNotNull, reason: 'palpitations in three visits');
  });

  testWidgets('the patient screen shows the timeline and the pattern', (tester) async {
    loadDemo(Lang.pt);
    final ines = Records.instance.patients.firstWhere((p) => p.name == 'Inês Ferreira');
    await phone(tester, PatientScreen(patientId: ines.id), size: const Size(2400, 6000));
    await tester.pump();
    expect(find.textContaining('Padrão ao longo do tempo', findRichText: true), findsOneWidget);
    expect(find.text('Linha do tempo de sintomas'), findsOneWidget);
    expect(find.text('Manchas na pele'), findsOneWidget);
  });

  test('access: each clinician sees only the patients in their care, emergency access opens all and is logged', () {
    loadDemo(Lang.pt);
    final access = ClinicianAccess.instance;
    access.signInAs(rheumatologist);
    final visible = [for (final p in Records.instance.patients) if (access.canSee(p)) p.name];
    expect(visible, ['Inês Ferreira'], reason: 'the rheumatologist only sees the patient referred to her care team');
    access.startBreakGlass('Patient collapsed in the waiting room');
    expect(Records.instance.patients.every(access.canSee), isTrue);
    expect(Audit.instance.events.first.action, 'break_glass');
    expect(Audit.instance.events.first.who, rheumatologist.id);
    access.signOut();
    access.signInAs(familyDoctor);
    expect(access.breakGlass, isFalse, reason: 'emergency access ends at sign-out');
    expect(Records.instance.patients.every(access.canSee), isTrue, reason: 'the family doctor looks after everyone here');
  });

  testWidgets('access log: opening a pre-visit is recorded with who and which patient', (tester) async {
    loadDemo(Lang.pt);
    ClinicianAccess.instance.signInAs(familyDoctor);
    await phone(tester, const ClinicianHome(), size: const Size(2400, 6000));
    await tester.tap(find.textContaining('Inês Ferreira').first);
    await tester.pumpAndSettle();
    final opened = Audit.instance.events.firstWhere((e) => e.action == 'open_previsit');
    expect(opened.who, familyDoctor.id);
    expect(Records.instance.patient(opened.patientId!)?.name, 'Inês Ferreira');
  });

  test('pre-visit questions agree with a woman in Portuguese', () {
    final light = conceptsById['photophobia']!;
    expect(light.ask(Lang.pt, sex: Sex.female), 'A luz incomoda-a?');
    expect(light.ask(Lang.pt, sex: Sex.male), 'A luz incomoda-o?');
    expect(light.ask(Lang.en, sex: Sex.female), 'Does light bother you?');
  });

  test('demo: made-up patients with history and three pre-visits waiting, loaded once', () {
    loadDemo(Lang.pt);
    loadDemo(Lang.pt);
    expect(Records.instance.patients.length, 7);
    expect(Inbox.instance.items.length, 5);
    expect(Inbox.instance.items.first.emergency, isTrue, reason: 'the emergency comes first');
    final carlos = Records.instance.patients.firstWhere((p) => p.name == 'Carlos Mendes');
    expect(Records.instance.reportsFor(carlos.id).length, 2);
  });

  testWidgets('the PT | EN switch turns the screens to English', (tester) async {
    await phone(tester, const SymptomBridgeApp());
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Start the pre-visit questions'), findsOneWidget);
    expect(find.text('Começar a pré-consulta'), findsNothing);
  });

  testWidgets('English consultation: a stroke told by a relative raises the flag', (tester) async {
    final session = Session(lang: Lang.en);
    appLang.value = Lang.en;
    await phone(tester, ConsultScreen(session: session), size: const Size(2400, 1600));
    session.load("Patient: My husband's face is drooping on one side and he can't lift his arm.");
    await tester.pump();
    expect(find.text('Possible stroke (FAST)'), findsOneWidget);
    expect(find.text('EMERGENCY'), findsOneWidget);
    expect(session.transcript, startsWith('Patient: '));
  });

  testWidgets('English pre-visit: chest pain asks the safety question in English', (tester) async {
    appLang.value = Lang.en;
    await phone(tester, const IntakeScreen());
    expect(find.textContaining('are you a man or a woman?'), findsOneWidget);
    await introduce(tester, sex: 'Man', age: '58');
    expect(find.textContaining('What brings you in today?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'I have a tightness in my chest.');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(find.text('Does the pain spread to the arm, jaw or neck?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Yes'));
    await tester.pump();
    expect(find.textContaining('tell a healthcare professional now'), findsOneWidget);
    expect(find.textContaining('coronary'), findsNothing);
  });
}
