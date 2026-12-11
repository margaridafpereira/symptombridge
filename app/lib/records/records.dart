import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:symptom_engine/symptom_engine.dart';

import '../session.dart';
import 'storage.dart';

/// A patient as the clinic knows them. The health number (número de utente)
/// is what ties visits together; without it, the same name and birth year do.
class Patient {
  Patient({required this.id, required this.name, this.healthNumber, this.birthYear, required this.createdAt});

  final String id;
  final String name;
  final String? healthNumber;
  final int? birthYear;
  final DateTime createdAt;

  int? ageOn(DateTime day) => birthYear == null ? null : day.year - birthYear!;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (healthNumber != null) 'healthNumber': healthNumber,
        if (birthYear != null) 'birthYear': birthYear,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Patient.fromJson(Map<String, dynamic> j) => Patient(
        id: j['id'] as String,
        name: j['name'] as String,
        healthNumber: j['healthNumber'] as String?,
        birthYear: j['birthYear'] as int?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

enum ReportKind { preVisit, consultation }

/// A red flag as it stood when the report was written.
class ReportFlag {
  const ReportFlag(this.label, this.emergency, this.action);
  final String label;
  final bool emergency;
  final String action;

  Map<String, dynamic> toJson() => {'label': label, 'emergency': emergency, 'action': action};
  factory ReportFlag.fromJson(Map<String, dynamic> j) =>
      ReportFlag(j['label'] as String, j['emergency'] as bool, j['action'] as String);
}

/// What was found in one visit, frozen when it was saved: a later version of
/// the rules never rewrites an old report. The clinician's own assessment and
/// plan are the only parts written by hand.
class ClinicalReport {
  ClinicalReport({
    required this.id,
    required this.patientId,
    required this.kind,
    required this.createdAt,
    required this.lang,
    required this.transcript,
    required this.complaints,
    required this.denied,
    required this.facts,
    required this.redFlags,
    required this.hypotheses,
    this.assessment = '',
    this.plan = '',
  });

  final String id;
  final String patientId;
  final ReportKind kind;
  final DateTime createdAt;
  final Lang lang;
  final String transcript;

  /// "Dor torácica — «um aperto no peito»": the finding and the words it came from.
  final List<String> complaints;
  final List<String> denied;

  /// Age, temperature, pain score, duration, as label and value.
  final List<(String, String)> facts;
  final List<ReportFlag> redFlags;
  final List<String> hypotheses;

  /// Written by the clinician.
  final String assessment;
  final String plan;

  bool get emergency => redFlags.any((f) => f.emergency);

  /// The first complaints, for lists.
  String summary() => complaints.isEmpty
      ? lang.pick('Sem sintomas identificados', 'No symptoms found')
      : complaints.take(3).map((c) => c.split(' — ').first).join(', ');

  String kindLabel(Lang l) => switch (kind) {
        ReportKind.preVisit => l.pick('Pré-consulta', 'Pre-visit'),
        ReportKind.consultation => l.pick('Consulta', 'Consultation'),
      };

  /// Builds the draft from what the session holds now.
  factory ClinicalReport.fromSession(
    Session session, {
    required String patientId,
    required ReportKind kind,
    String assessment = '',
    String plan = '',
    DateTime? at,
  }) {
    final l = session.lang;
    final a = session.assessment;
    final e = a.extraction;
    String withWords(Finding f) => f.evidence.isEmpty ? f.concept.label(l) : '${f.concept.label(l)} — «${f.evidence}»';
    return ClinicalReport(
      id: Records.newId(),
      patientId: patientId,
      kind: kind,
      createdAt: at ?? DateTime.now(),
      lang: l,
      transcript: session.transcript,
      complaints: [for (final f in e.present) withWords(f)],
      denied: [for (final f in e.absent) f.concept.label(l)],
      facts: [
        if (e.age != null) (l.pick('Idade referida', 'Stated age'), l.pick('${e.age} anos', '${e.age} years')),
        if (e.temperature != null) (l.pick('Temperatura', 'Temperature'), '${e.temperature!.toStringAsFixed(1)} °C'),
        if (e.severity != null) (l.pick('Dor', 'Pain'), '${e.severity}/10'),
        if (e.durations.isNotEmpty) (l.pick('Duração', 'Duration'), e.durations.join(' · ')),
      ],
      redFlags: [
        for (final f in a.redFlags) ReportFlag(f.label(l), f.urgency == Urgency.emergency, l.pick(f.actionPt, f.actionEn)),
      ],
      hypotheses: [for (final h in a.hypotheses) h.condition.label(l)],
      assessment: assessment,
      plan: plan,
    );
  }

  ClinicalReport copyWith({String? assessment, String? plan}) => ClinicalReport(
        id: id,
        patientId: patientId,
        kind: kind,
        createdAt: createdAt,
        lang: lang,
        transcript: transcript,
        complaints: complaints,
        denied: denied,
        facts: facts,
        redFlags: redFlags,
        hypotheses: hypotheses,
        assessment: assessment ?? this.assessment,
        plan: plan ?? this.plan,
      );

  /// Plain text, to paste into another system or print.
  String toText(Patient p) {
    final l = lang;
    final b = StringBuffer()
      ..writeln('${l.pick('RELATÓRIO CLÍNICO', 'CLINICAL REPORT')} · ${kindLabel(l)} · ${formatDateTime(createdAt)}')
      ..writeln('${l.pick('Doente', 'Patient')}: ${p.name}'
          '${p.healthNumber != null ? ' · ${l.pick('N.º utente', 'Health no.')} ${p.healthNumber}' : ''}'
          '${p.birthYear != null ? ' · ${l.pick('${p.ageOn(createdAt)} anos', '${p.ageOn(createdAt)} years')}' : ''}')
      ..writeln();
    void section(String title, Iterable<String> lines) {
      if (lines.isEmpty) return;
      b.writeln(title);
      for (final x in lines) {
        b.writeln('- $x');
      }
      b.writeln();
    }

    section(l.pick('Sinais de alarme', 'Red flags'),
        redFlags.map((f) => '${f.emergency ? l.pick('EMERGENTE', 'EMERGENCY') : l.pick('URGENTE', 'URGENT')}: ${f.label}. ${f.action}'));
    section(l.pick('Queixas', 'Complaints'), complaints);
    section(l.pick('Dados', 'Details'), facts.map((f) => '${f.$1}: ${f.$2}'));
    section(l.pick('Nega', 'Denies'), denied);
    section(l.pick('Hipóteses sugeridas (apoio à decisão)', 'Suggested hypotheses (decision support)'), hypotheses);
    if (assessment.trim().isNotEmpty) b..writeln(l.pick('Avaliação do médico', "Clinician's assessment"))..writeln(assessment.trim())..writeln();
    if (plan.trim().isNotEmpty) b..writeln(l.pick('Plano', 'Plan'))..writeln(plan.trim())..writeln();
    b..writeln(l.pick('Transcrição', 'Transcript'))..writeln(transcript);
    return b.toString().trimRight();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'patientId': patientId,
        'kind': kind.name,
        'createdAt': createdAt.toIso8601String(),
        'lang': lang.name,
        'transcript': transcript,
        'complaints': complaints,
        'denied': denied,
        'facts': [for (final f in facts) [f.$1, f.$2]],
        'redFlags': [for (final f in redFlags) f.toJson()],
        'hypotheses': hypotheses,
        'assessment': assessment,
        'plan': plan,
      };

  factory ClinicalReport.fromJson(Map<String, dynamic> j) => ClinicalReport(
        id: j['id'] as String,
        patientId: j['patientId'] as String,
        kind: ReportKind.values.byName(j['kind'] as String),
        createdAt: DateTime.parse(j['createdAt'] as String),
        lang: Lang.values.byName(j['lang'] as String),
        transcript: j['transcript'] as String,
        complaints: (j['complaints'] as List).cast<String>(),
        denied: (j['denied'] as List).cast<String>(),
        facts: [for (final f in j['facts'] as List) ((f as List)[0] as String, f[1] as String)],
        redFlags: [for (final f in j['redFlags'] as List) ReportFlag.fromJson(f as Map<String, dynamic>)],
        hypotheses: (j['hypotheses'] as List).cast<String>(),
        assessment: j['assessment'] as String? ?? '',
        plan: j['plan'] as String? ?? '',
      );
}

String formatDate(DateTime t) =>
    '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

String formatDateTime(DateTime t) =>
    '${formatDate(t)} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Patients and their reports, kept in this browser.
class Records extends ChangeNotifier {
  Records._();
  static final instance = Records._();

  static const _key = 'symptombridge.records.v1';
  static int _counter = 0;

  static String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${(_counter++).toRadixString(36)}';

  final _patients = <String, Patient>{};
  final _reports = <ClinicalReport>[];
  bool _loaded = false;

  void _load() {
    if (_loaded) return;
    _loaded = true;
    final raw = readStore(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      for (final p in j['patients'] as List) {
        final patient = Patient.fromJson(p as Map<String, dynamic>);
        _patients[patient.id] = patient;
      }
      for (final r in j['reports'] as List) {
        _reports.add(ClinicalReport.fromJson(r as Map<String, dynamic>));
      }
    } catch (_) {
      // A record written by an incompatible version: start clean rather than crash.
      _patients.clear();
      _reports.clear();
    }
  }

  void _save() {
    writeStore(_key, jsonEncode({
      'patients': [for (final p in _patients.values) p.toJson()],
      'reports': [for (final r in _reports) r.toJson()],
    }));
    notifyListeners();
  }

  /// Most recently seen first.
  List<Patient> get patients {
    _load();
    DateTime last(Patient p) => reportsFor(p.id).firstOrNull?.createdAt ?? p.createdAt;
    return _patients.values.toList()..sort((a, b) => last(b).compareTo(last(a)));
  }

  Patient? patient(String id) {
    _load();
    return _patients[id];
  }

  /// Newest first.
  List<ClinicalReport> reportsFor(String patientId) {
    _load();
    return _reports.where((r) => r.patientId == patientId).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// The same health number is the same patient; without one, the same name
  /// and birth year are.
  Patient findOrCreate({required String name, String? healthNumber, int? birthYear}) {
    _load();
    final n = name.trim();
    final hn = (healthNumber?.trim().isEmpty ?? true) ? null : healthNumber!.trim();
    String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final existing = _patients.values.where((p) => hn != null
        ? p.healthNumber == hn
        : (p.healthNumber == null && norm(p.name) == norm(n) && p.birthYear == birthYear));
    if (existing.isNotEmpty) return existing.first;
    final p = Patient(id: newId(), name: n, healthNumber: hn, birthYear: birthYear, createdAt: DateTime.now());
    _patients[p.id] = p;
    _save();
    return p;
  }

  /// Saves a new report, or replaces one with the same id (an edited report).
  void saveReport(ClinicalReport r) {
    _load();
    _reports
      ..removeWhere((x) => x.id == r.id)
      ..add(r);
    _save();
  }

  void deletePatient(String id) {
    _load();
    _patients.remove(id);
    _reports.removeWhere((r) => r.patientId == id);
    _save();
  }

  @visibleForTesting
  void reset() {
    _patients.clear();
    _reports.clear();
    _loaded = true;
  }
}
