// Takes the screenshots for the demo GIF in the README. Not part of the test
// suite: run it on purpose with
//   flutter test screenshots/demo_screens_test.dart
// then build the GIF with screenshots/make_gif.py.
//
// It lives outside test/ so CI doesn't run it, which the analyzer doesn't
// count as a test: it may still reset the stores between runs.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:symptom_engine/symptom_engine.dart' show Lang, Speaker;
import 'package:symptombridge/clinician/access.dart';
import 'package:symptombridge/screens/clinician_panel.dart';
import 'package:symptombridge/clinician/clinician_screens.dart';
import 'package:symptombridge/clinician/demo.dart';
import 'package:symptombridge/lang.dart';
import 'package:symptombridge/records/records.dart';
import 'package:symptombridge/records/records_screens.dart';
import 'package:symptombridge/screens/consult_screen.dart';
import 'package:symptombridge/screens/home.dart';
import 'package:symptombridge/screens/intake_screen.dart';
import 'package:symptombridge/theme.dart';

final _frame = GlobalKey();
const _out = 'screenshots/out';

/// The real fonts, so text reads as in the browser instead of test boxes.
Future<void> _loadFonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final f in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf', 'roboto-italic.ttf']) {
    roboto.addFont(Future.value(ByteData.sublistView(File('$dir/$f').readAsBytesSync())));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(File('$dir/materialicons-regular.otf').readAsBytesSync())));
  await icons.load();
}

Future<void> _show(WidgetTester tester, Widget home, {Size size = const Size(1280, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  await tester.pumpWidget(RepaintBoundary(
    key: _frame,
    child: LangScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home)),
  ));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 600));
  final boundary = _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> _say(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField).last, text);
  await tester.testTextInput.receiveAction(TextInputAction.send);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    ClinicianPanel.showModelStatus = false; // see its comment
    Directory(_out).createSync(recursive: true);
    await _loadFonts();
  });

  setUp(() {
    appLang.value = Lang.en;
    ClinicianAccess.instance.signOut();
    Inbox.instance.clear();
    Records.instance.reset();
  });

  testWidgets('demo screenshots', (tester) async {
    addTearDown(tester.view.reset);

    // 1. Home.
    await _show(tester, const HomeScreen(), size: const Size(1000, 760));
    await _shot(tester, '01-home');

    // 2. The pre-visit: who, then the complaint, then safety questions.
    await _show(tester, const IntakeScreen(), size: const Size(1000, 760));
    await tester.tap(find.widgetWithText(FilledButton, 'Woman'));
    await tester.pump(const Duration(milliseconds: 300));
    await _say(tester, '34');
    await _say(tester, "I've had a headache almost every day for two weeks, and I feel very tired.");
    await _say(tester, 'No, it came on gradually.');
    await _shot(tester, '02-previsit');

    // 3. The clinician's inbox, with the demo patients.
    loadDemo(Lang.en);
    ClinicianAccess.instance.signIn(ClinicianAccess.demoCode);
    await _show(tester, const ClinicianHome(), size: const Size(1000, 900));
    await _shot(tester, '03-inbox');

    // 4. Inês's pre-visit on the clinician's panel: the pattern over time on top.
    final ines = Inbox.instance.items.firstWhere((i) => i.patient?.name == 'Inês Ferreira');
    await _show(tester, ConsultScreen(session: ines.session, patient: ines.patient, preVisitReportId: ines.reportId),
        size: const Size(1440, 900));
    await _shot(tester, '04-panel');

    // 5. The visit goes on and the panel follows.
    ines.session
      ..add(Speaker.clinician, 'Have you had any rash or joint problems?')
      ..add(Speaker.patient, 'Yes, a few months ago I had a red rash and my knee was swollen.')
      ..add(Speaker.clinician, 'Any confusion or memory problems?')
      ..add(Speaker.patient, 'Sometimes I feel confused and I forget things.');
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, '05-visit');

    // 6. Her timeline: every visit, coloured by body system.
    await _show(tester, PatientScreen(patientId: ines.patient!.id), size: const Size(1000, 1100));
    await _shot(tester, '06-timeline');

    // 7. A report for the record.
    final report = Records.instance.reportsFor(ines.patient!.id).firstWhere((r) => r.kind == ReportKind.consultation);
    await _show(tester, ReportView(reportId: report.id, patientId: ines.patient!.id), size: const Size(1000, 900));
    await _shot(tester, '07-report');
  });
}
