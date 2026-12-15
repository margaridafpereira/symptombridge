import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:symptom_engine/symptom_engine.dart';

import 'lang.dart';

/// The Worker that holds the Gemini key. Empty means rules only.
/// Set at build time: --dart-define=SYMPTOMBRIDGE_API=https://…workers.dev
const workerUrl = String.fromEnvironment('SYMPTOMBRIDGE_API');

/// Feature flags, set at build time (GitHub repository variables
/// SB_READ_ALOUD and SB_VOICE_AGENT, then re-run the Pages workflow).
/// Reading the pre-visit questions aloud is off until a European Portuguese
/// voice is configured; the voice agent is on.
const readAloudEnabled = bool.fromEnvironment('SB_READ_ALOUD', defaultValue: false);
const voiceAgentEnabled = bool.fromEnvironment('SB_VOICE_AGENT', defaultValue: true);

/// One conversation, from either mode. Each new line is assessed straight
/// away with the rules; the language model runs after a pause, so the free
/// quota is not spent on every word.
class Session extends ChangeNotifier {
  /// [rulesOnly] never calls the model: for the demo examples, so loading
  /// them doesn't spend the free quota.
  Session({Understander? understander, Lang? lang, bool rulesOnly = false, this.modelDelay = const Duration(milliseconds: 1500)})
      : understander = rulesOnly ? null : understander ?? (workerUrl.isEmpty ? null : WorkerUnderstander(Uri.parse(workerUrl))),
        lang = lang ?? appLang.value;

  /// The language this conversation is held in, fixed when it starts: it
  /// decides the lexicon, the speech recognition and the transcript labels.
  final Lang lang;

  final Understander? understander;
  final Duration modelDelay;

  final turns = <Utterance>[];

  /// What is being said right now, not final yet.
  String interim = '';
  Speaker interimSpeaker = Speaker.patient;

  late Assessment assessment = assess('', lang: lang);
  bool modelRunning = false;
  String? modelError;
  bool get usesModel => understander != null;

  Timer? _debounce;
  int _generation = 0;

  String get transcript => turns
      .map((t) => '${t.speaker == Speaker.clinician ? lang.pick('Médico', 'Doctor') : lang.pick('Doente', 'Patient')}: ${t.text}')
      .join('\n');

  void add(Speaker speaker, String text) {
    final t = text.trim();
    if (t.isEmpty) return;
    turns.add(Utterance(speaker, t));
    interim = '';
    _assess();
  }

  void setInterim(Speaker speaker, String text) {
    interimSpeaker = speaker;
    interim = text;
    notifyListeners();
  }

  void load(String transcript) {
    turns
      ..clear()
      ..addAll(parseTranscript(transcript));
    _assess(immediateModel: true);
  }

  void clear() {
    turns.clear();
    interim = '';
    modelError = null;
    _debounce?.cancel();
    _generation++;
    assessment = assess('', lang: lang);
    notifyListeners();
  }

  void _assess({bool immediateModel = false}) {
    assessment = assess(transcript, lang: lang);
    notifyListeners();
    final model = understander;
    if (model == null) return;
    _debounce?.cancel();
    _debounce = Timer(immediateModel ? Duration.zero : modelDelay, () => _runModel(model));
  }

  Future<void> _runModel(Understander model) async {
    final generation = ++_generation;
    final text = transcript;
    modelRunning = true;
    notifyListeners();
    final a = await assessWith(text, model, lang: lang);
    if (generation != _generation) return; // a newer line arrived meanwhile
    assessment = a;
    modelError = a.modelError;
    modelRunning = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
