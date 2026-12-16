// Frames for docs/walkthrough.gif: the app used end to end, text typed
// letter by letter and a marker where each tap lands. Not part of the test
// suite: run it on purpose with
//   flutter test screenshots/walkthrough_test.dart
// then build the GIF with screenshots/make_walkthrough_gif.py.
//
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:symptom_engine/symptom_engine.dart' show Lang, Speaker;
import 'package:symptombridge/clinician/access.dart';
import 'package:symptombridge/screens/clinician_panel.dart';
import 'package:symptombridge/clinician/demo.dart';
import 'package:symptombridge/lang.dart';
import 'package:symptombridge/records/records.dart';
import 'package:symptombridge/screens/home.dart';
import 'package:symptombridge/theme.dart';

const _out = 'screenshots/out/walk';
const _size = Size(1180, 740);
final _frame = GlobalKey();
final _frames = <Map<String, Object?>>[];
var _caption = '';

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

/// Saves what is on screen now, held for [ms], with a tap marker on [tap].
Future<void> _shot(WidgetTester tester, {int ms = 1400, Finder? tap}) async {
  await tester.pump(const Duration(milliseconds: 50));
  final boundary = _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final name = 'f${_frames.length.toString().padLeft(3, '0')}';
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  final at = tap == null ? null : tester.getCenter(tap.first);
  _frames.add({'file': '$name.png', 'caption': _caption, 'ms': ms, if (at != null) 'tap': [at.dx, at.dy]});
}

/// Shows where the tap lands, then taps.
Future<void> _tap(WidgetTester tester, Finder target, {int ms = 900}) async {
  await tester.ensureVisible(target.first);
  await tester.pump(const Duration(milliseconds: 200));
  await _shot(tester, tap: target, ms: ms);
  await tester.tap(target.first);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Types [text] a few letters at a time, a frame for each.
Future<void> _type(WidgetTester tester, Finder field, String text, {bool send = false}) async {
  final words = text.split(' ');
  for (var i = 1; i <= words.length; i++) {
    await tester.enterText(field.first, words.take(i).join(' '));
    await tester.pump(const Duration(milliseconds: 30));
    await _shot(tester, ms: i == words.length ? 700 : 140);
  }
  if (send) {
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  setUpAll(() async {
    ClinicianPanel.showModelStatus = false; // see its comment
    final dir = Directory(_out);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    await _loadFonts();
  });

  setUp(() {
    appLang.value = Lang.en;
    ClinicianAccess.instance.signOut();
    Inbox.instance.clear();
    Records.instance.reset();
  });

  testWidgets('walkthrough', (tester) async {
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // The demo's patients are already on file, Inês among them.
    loadDemo(Lang.en);
    await tester.pumpWidget(RepaintBoundary(
      key: _frame,
      child: LangScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: const HomeScreen())),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    final input = find.byType(TextField);

    _caption = 'Before the visit, the patient tells their story';
    await _shot(tester, ms: 2200);
    await _tap(tester, find.text('Start the pre-visit questions'));

    _caption = 'A few questions first, so the rest fit the patient';
    await _shot(tester, ms: 1200);
    await _tap(tester, find.widgetWithText(FilledButton, 'Woman'));
    await _type(tester, input.last, '34', send: true);

    _caption = 'Then the story, in their own words';
    await _shot(tester, ms: 900);
    await _type(tester, input.last, "I've had a headache almost every day for two weeks, and I feel very tired.", send: true);

    _caption = 'Safety questions come first. No diagnosis is ever shown to the patient';
    await _shot(tester, ms: 1600);
    await _type(tester, input.last, 'No, it came on gradually.', send: true);
    await _shot(tester, ms: 1000);
    await _tap(tester, find.widgetWithText(OutlinedButton, 'No'));
    await _shot(tester, ms: 1000);

    _caption = 'Sent to the doctor, with who the patient is';
    await _tap(tester, find.text('Finish and send to the doctor'));
    await _type(tester, find.widgetWithText(TextField, 'Name'), 'Inês Ferreira');
    await _type(tester, find.widgetWithText(TextField, 'Health number (optional)'), '900000007');
    await _tap(tester, find.text('Continue'));
    await _shot(tester, ms: 1400);

    _caption = "The clinician's side: one tap in the demo";
    await _tap(tester, find.textContaining("I'm the clinician"));
    await _shot(tester, ms: 900);
    await _tap(tester, find.textContaining('Demo: sign in'));

    _caption = 'Each clinician sees only the patients in their care';
    await _shot(tester, ms: 1800);
    _caption = 'Pre-visits waiting, emergencies first';
    // The access log card pushes the inbox down: bring it into view.
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, ms: 2200);
    await _tap(tester, find.textContaining('Inês Ferreira').last);

    _caption = 'Her story across 13 months: a pattern no single visit showed';
    await _shot(tester, ms: 4200);

    _caption = 'The visit goes on, and the panel follows the conversation';
    final segments = find.byType(SegmentedButton<Speaker>);
    await _tap(tester, find.descendant(of: segments, matching: find.text('Doctor')));
    await _type(tester, input.last, 'Have you had any rash or joint problems?', send: true);
    await _tap(tester, find.descendant(of: segments, matching: find.text('Patient')));
    await _type(tester, input.last, 'Yes, a few months ago I had a red rash and my knee was swollen.', send: true);
    await _shot(tester, ms: 2400);
    await _tap(tester, find.descendant(of: segments, matching: find.text('Doctor')));
    await _type(tester, input.last, 'Any confusion or memory problems?', send: true);
    await _tap(tester, find.descendant(of: segments, matching: find.text('Patient')));
    await _type(tester, input.last, 'Sometimes I feel confused and I forget things.', send: true);
    _caption = 'Red flags, hypotheses, questions to ask and tests to consider, in one view';
    await _shot(tester, ms: 3200);

    _caption = 'The report writes itself; the clinician adds the assessment and plan';
    await _tap(tester, find.byTooltip('Clinical report'));
    await _shot(tester, ms: 1800);
    final assessment = find.widgetWithText(TextField, 'Examination, working diagnosis…');
    await tester.scrollUntilVisible(assessment, 300, scrollable: find.byType(Scrollable).last);
    await tester.pump(const Duration(milliseconds: 200));
    await _type(tester, assessment, 'Symptoms across four body systems for a year: rule out systemic autoimmune disease.');
    await _type(tester, find.widgetWithText(TextField, 'Tests ordered, treatment, follow-up…'),
        'ANA, anti-dsDNA, complement, ESR and CRP. Brain MRI. Refer to rheumatology and neurology.');
    await _tap(tester, find.text('Save to history'));

    _caption = 'Every visit on one timeline, coloured by body system';
    await _shot(tester, ms: 3600);

    _caption = 'Ready for the clinical record: print it, or export it as FHIR';
    await _tap(tester, find.textContaining('Consultation ·').first);
    await _shot(tester, ms: 1200);
    await _tap(tester, find.byTooltip('Export as FHIR (JSON)'));
    await tester.pump(const Duration(seconds: 1)); // the "exported" message slides in
    await _shot(tester, ms: 3000);

    File('$_out/frames.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
      'width': _size.width,
      'height': _size.height,
      'frames': _frames,
    }));
  });
}
