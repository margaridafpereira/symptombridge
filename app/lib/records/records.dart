import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:symptom_engine/symptom_engine.dart';

import '../session.dart';
import 'storage.dart';

/// A patient as the clinic knows them. The health number (número de utente)
/// is what ties visits together; without it, the same name and birth year do.
class Patient {
  Patient({required this.id, required this.name, this.healthNumber, this.birthYear, required this.createdAt, this.careTeam = const []});

  final String id;
  final String name;
  final String? healthNumber;
  final int? birthYear;
  final DateTime createdAt;

  /// The clinicians who look after this patient (demo access rule: only they
  /// see the record). Empty in records from before the rule: visible to all.
  final List<String> careTeam;

  int? ageOn(DateTime day) => birthYear == null ? null : day.year - birthYear!;

  Patient withCareTeam(List<String> team) =>
      Patient(id: id, name: name, healthNumber: healthNumber, birthYear: birthYear, createdAt: createdAt, careTeam: team);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (healthNumber != null) 'healthNumber': healthNumber,
        if (birthYear != null) 'birthYear': birthYear,
        'createdAt': createdAt.toIso8601String(),
        if (careTeam.isNotEmpty) 'careTeam': careTeam,
      };

  factory Patient.fromJson(Map<String, dynamic> j) => Patient(
        id: j['id'] as String,
        name: j['name'] as String,
        healthNumber: j['healthNumber'] as String?,
        birthYear: j['birthYear'] as int?,
        createdAt: DateTime.parse(j['createdAt'] as String),
        careTeam: (j['careTeam'] as List? ?? const []).cast<String>(),
      );
}

enum ReportKind { preVisit, consultation }

/// One finding as the engine read it, kept for export with its code.
class CodedFinding {
  const CodedFinding(this.conceptId, this.present, this.quote);
  final String conceptId;
  final bool present;
  final String quote;

  Map<String, dynamic> toJson() => {'id': conceptId, 'present': present, 'quote': quote};
  factory CodedFinding.fromJson(Map<String, dynamic> j) =>
      CodedFinding(j['id'] as String, j['present'] as bool, j['quote'] as String? ?? '');
}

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
    this.tests = const [],
    this.treatment = const [],
    this.coded = const [],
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

  /// From the knowledge base for the top hypotheses, when the report was made.
  /// No usual treatment when an emergency red flag was up.
  final List<String> tests;
  final List<String> treatment;

  /// Each finding as the engine knows it (concept id, present or denied, the
  /// patient's words), for exporting with codes. Empty in older reports.
  final List<CodedFinding> coded;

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
    String? id,
  }) {
    final l = session.lang;
    final a = session.assessment;
    final e = a.extraction;
    String withWords(Finding f) => f.evidence.isEmpty ? f.concept.label(l) : '${f.concept.label(l)} — «${f.evidence}»';
    return ClinicalReport(
      id: id ?? Records.newId(),
      patientId: patientId,
      kind: kind,
      createdAt: at ?? DateTime.now(),
      lang: l,
      transcript: session.transcript,
      complaints: [for (final f in e.present) withWords(f)],
      denied: [for (final f in e.absent) f.concept.label(l)],
      facts: [
        if (e.sex != null)
          (l.pick('Sexo referido', 'Stated sex'), e.sex == Sex.male ? l.pick('Masculino', 'Male') : l.pick('Feminino', 'Female')),
        if (e.age != null) (l.pick('Idade referida', 'Stated age'), l.pick('${e.age} anos', '${e.age} years')),
        if (e.temperature != null) (l.pick('Temperatura', 'Temperature'), '${e.temperature!.toStringAsFixed(1)} °C'),
        if (e.severity != null) (l.pick('Dor', 'Pain'), '${e.severity}/10'),
        if (e.durations.isNotEmpty) (l.pick('Duração', 'Duration'), e.durations.join(' · ')),
      ],
      redFlags: [
        for (final f in a.redFlags) ReportFlag(f.label(l), f.urgency == Urgency.emergency, l.pick(f.actionPt, f.actionEn)),
      ],
      hypotheses: [for (final h in a.hypotheses) h.condition.label(l)],
      coded: [for (final f in e.findings.values) CodedFinding(f.concept.id, f.present, f.evidence)],
      tests: {
        for (final h in a.hypotheses.take(3)) ...?workupFor(h.condition)?.tests(l),
      }.toList(),
      treatment: a.redFlags.any((f) => f.urgency == Urgency.emergency)
          ? const []
          : {
              for (final h in a.hypotheses.take(3)) ...?workupFor(h.condition)?.treatment(l),
            }.toList(),
      assessment: assessment,
      plan: plan,
    );
  }

  ClinicalReport copyWith({String? assessment, String? plan, String? patientId}) => ClinicalReport(
        id: id,
        patientId: patientId ?? this.patientId,
        kind: kind,
        createdAt: createdAt,
        lang: lang,
        transcript: transcript,
        complaints: complaints,
        denied: denied,
        facts: facts,
        redFlags: redFlags,
        hypotheses: hypotheses,
        tests: tests,
        treatment: treatment,
        coded: coded,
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
    section(l.pick('Exames a considerar', 'Tests to consider'), tests);
    section(l.pick('Tratamento habitual (orientação geral, sem doses)', 'Usual treatment (general guidance, no doses)'), treatment);
    if (assessment.trim().isNotEmpty) b..writeln(l.pick('Avaliação do médico', "Clinician's assessment"))..writeln(assessment.trim())..writeln();
    if (plan.trim().isNotEmpty) b..writeln(l.pick('Plano', 'Plan'))..writeln(plan.trim())..writeln();
    b..writeln(l.pick('Transcrição', 'Transcript'))..writeln(transcript);
    return b.toString().trimRight();
  }

  /// A printable page; the browser's print dialog also saves it as PDF.
  String toHtml(Patient p) {
    final l = lang;
    const esc = HtmlEscape();
    String list(String title, Iterable<String> items) => items.isEmpty
        ? ''
        : '<h2>${esc.convert(title)}</h2><ul>${items.map((x) => '<li>${esc.convert(x)}</li>').join()}</ul>';
    String text(String title, String body) =>
        body.trim().isEmpty ? '' : '<h2>${esc.convert(title)}</h2><p class="pre">${esc.convert(body.trim())}</p>';
    final who = [
      if (p.healthNumber != null) '${l.pick('N.º utente', 'Health no.')} ${p.healthNumber}',
      if (p.birthYear != null) l.pick('${p.ageOn(createdAt)} anos', '${p.ageOn(createdAt)} years'),
    ].join(' · ');
    final flags = redFlags
        .map((f) => '<div class="flag ${f.emergency ? 'emergency' : 'urgent'}"><b>'
            '${f.emergency ? l.pick('EMERGENTE', 'EMERGENCY') : l.pick('URGENTE', 'URGENT')}</b> '
            '${esc.convert(f.label)}<br>${esc.convert(f.action)}</div>')
        .join();
    final title = '${l.pick('Relatório clínico', 'Clinical report')} · ${p.name} · ${formatDate(createdAt)}';
    return '''<!doctype html>
<html lang="${l == Lang.pt ? 'pt-PT' : 'en'}"><head><meta charset="utf-8"><title>${esc.convert(title)}</title>
<style>
body{font:14px/1.45 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;color:#1a1a1a;max-width:720px;margin:32px auto;padding:0 16px}
h1{font-size:20px;margin:0 0 4px}h2{font-size:15px;margin:20px 0 6px;border-bottom:1px solid #ddd;padding-bottom:3px}
.meta{color:#555}.flag{border:1.5px solid;border-radius:8px;padding:8px 10px;margin:10px 0}
.emergency{border-color:#b3261e}.emergency b{color:#b3261e}.urgent{border-color:#b26a00}.urgent b{color:#b26a00}
ul{margin:0;padding-left:20px}.pre{white-space:pre-wrap;margin:0}.small{color:#666;font-size:12px;margin-top:28px}
@media print{body{margin:0}}
</style></head><body>
<h1>${esc.convert(l.pick('Relatório clínico', 'Clinical report'))} · ${esc.convert(kindLabel(l))}</h1>
<div class="meta">${esc.convert(formatDateTime(createdAt))}</div>
<h2>${esc.convert(l.pick('Doente', 'Patient'))}</h2><p class="pre">${esc.convert(p.name)}${who.isEmpty ? '' : ' · ${esc.convert(who)}'}</p>
$flags
${list(l.pick('Queixas', 'Complaints'), complaints)}
${list(l.pick('Dados', 'Details'), facts.map((f) => '${f.$1}: ${f.$2}'))}
${list(l.pick('Nega', 'Denies'), denied)}
${list(l.pick('Hipóteses sugeridas (apoio à decisão)', 'Suggested hypotheses (decision support)'), hypotheses)}
${list(l.pick('Exames a considerar', 'Tests to consider'), tests)}
${list(l.pick('Tratamento habitual (orientação geral, sem doses)', 'Usual treatment (general guidance, no doses)'), treatment)}
${text(l.pick('Avaliação do médico', "Clinician's assessment"), assessment)}
${text(l.pick('Plano', 'Plan'), plan)}
${text(l.pick('Transcrição', 'Transcript'), transcript)}
<p class="small">${esc.convert(l.pick('SymptomBridge, demonstração. Não é um dispositivo médico: as hipóteses são sugestões, o diagnóstico é do médico.', 'SymptomBridge demo. Not a medical device: the hypotheses are suggestions, the diagnosis is the clinician\'s.'))}</p>
</body></html>''';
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
        'tests': tests,
        'treatment': treatment,
        'coded': [for (final c in coded) c.toJson()],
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
        // Reports saved before these existed have none.
        tests: (j['tests'] as List? ?? const []).cast<String>(),
        treatment: (j['treatment'] as List? ?? const []).cast<String>(),
        coded: [for (final c in j['coded'] as List? ?? const []) CodedFinding.fromJson(c as Map<String, dynamic>)],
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

  /// Complaints that keep coming back or crossing body systems across this
  /// patient's visits. Reports from before findings were kept coded are left out.
  PatternAlert? patternFor(String patientId, {DateTime? now}) => longitudinalPattern([
        for (final r in reportsFor(patientId))
          if (r.coded.isNotEmpty) Visit(r.createdAt, {for (final c in r.coded) if (c.present) c.conceptId}),
      ], now: now);

  /// The same health number is the same patient; without one, the same name
  /// and birth year are.
  ///
  /// [careTeam] joins the given clinicians to the patient's care team (a
  /// pre-visit goes to the family doctor; a clinician who opens a new record
  /// looks after that patient).
  Patient findOrCreate({required String name, String? healthNumber, int? birthYear, List<String> careTeam = const []}) {
    _load();
    final n = name.trim();
    final hn = (healthNumber?.trim().isEmpty ?? true) ? null : healthNumber!.trim();
    String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final existing = _patients.values.where((p) => hn != null
        ? p.healthNumber == hn
        : (p.healthNumber == null && norm(p.name) == norm(n) && p.birthYear == birthYear));
    if (existing.isNotEmpty) {
      final p = existing.first;
      final missing = careTeam.where((c) => !p.careTeam.contains(c)).toList();
      return missing.isEmpty || p.careTeam.isEmpty ? p : setCareTeam(p.id, [...p.careTeam, ...missing]);
    }
    final p = Patient(id: newId(), name: n, healthNumber: hn, birthYear: birthYear, createdAt: DateTime.now(), careTeam: careTeam);
    _patients[p.id] = p;
    _save();
    return p;
  }

  /// Who looks after this patient, replacing the team.
  Patient setCareTeam(String patientId, List<String> team) {
    _load();
    final p = _patients[patientId]!.withCareTeam(team);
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

  /// Drops the reports that match, keeping the patients (the demo switching
  /// language swaps its own reports and nothing else).
  void removeReports(bool Function(ClinicalReport r) test) {
    _load();
    final before = _reports.length;
    _reports.removeWhere(test);
    if (_reports.length != before) _save();
  }

  void deletePatient(String id) {
    _load();
    _patients.remove(id);
    _reports.removeWhere((r) => r.patientId == id);
    _save();
  }

  static const _format = 'symptombridge.records';

  /// Everything on file, to keep a copy or move it to another browser.
  String exportJson() {
    _load();
    return const JsonEncoder.withIndent('  ').convert({
      'format': _format,
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'patients': [for (final p in _patients.values) p.toJson()],
      'reports': [for (final r in _reports) r.toJson()],
    });
  }

  /// Adds what a file from [exportJson] has and this browser doesn't. Nothing
  /// here is overwritten: a patient already on file (same id, or same health
  /// number) keeps their record and gets the new reports; a report already on
  /// file is left as it is. Throws [FormatException] if the file isn't one of
  /// ours, before changing anything.
  ({int patients, int reports}) importJson(String raw) {
    _load();
    final List<Patient> patients;
    final List<ClinicalReport> reports;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['format'] != _format) throw const FormatException('not a SymptomBridge file');
      patients = [for (final p in j['patients'] as List) Patient.fromJson(p as Map<String, dynamic>)];
      reports = [for (final r in j['reports'] as List) ClinicalReport.fromJson(r as Map<String, dynamic>)];
    } on FormatException {
      rethrow;
    } catch (e) {
      throw FormatException('unreadable records file: $e');
    }
    final idMap = <String, String>{};
    var newPatients = 0;
    for (final p in patients) {
      final same = _patients[p.id] ??
          (p.healthNumber == null ? null : _patients.values.where((x) => x.healthNumber == p.healthNumber).firstOrNull);
      if (same != null) {
        idMap[p.id] = same.id;
      } else {
        _patients[p.id] = p;
        idMap[p.id] = p.id;
        newPatients++;
      }
    }
    final known = {for (final r in _reports) r.id};
    var newReports = 0;
    for (final r in reports) {
      final owner = idMap[r.patientId];
      if (owner == null || known.contains(r.id)) continue;
      _reports.add(r.copyWith(patientId: owner));
      newReports++;
    }
    if (newPatients + newReports > 0) _save();
    return (patients: newPatients, reports: newReports);
  }

  @visibleForTesting
  void reset() {
    _patients.clear();
    _reports.clear();
    _loaded = true;
  }
}
