import 'dart:convert';
import 'dart:math';

import 'package:symptom_engine/symptom_engine.dart';

import 'records.dart';

/// A report as an HL7 FHIR R4 document Bundle, so it could go into a clinical
/// record: the Composition with every section in words, the Patient, each
/// finding as an Observation (SNOMED CT where the knowledge base has a code,
/// present or absent), red flags as Flags and the hypotheses as provisional
/// Conditions. Decision support, so nothing is marked as confirmed.
String reportToFhir(ClinicalReport r, Patient p, {Random? random}) {
  final rnd = random ?? Random.secure();
  String uuid() {
    final b = List<int>.generate(16, (_) => rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return 'urn:uuid:${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  final l = r.lang;
  final when = r.createdAt.toUtc().toIso8601String();
  const snomed = 'http://snomed.info/sct';
  const esc = HtmlEscape();
  Map<String, dynamic> narrative(Iterable<String> lines) => {
        'status': 'generated',
        'div': '<div xmlns="http://www.w3.org/1999/xhtml">${lines.map((x) => '<p>${esc.convert(x)}</p>').join()}</div>',
      };

  final patientRef = uuid();
  final entries = <Map<String, dynamic>>[];
  String add(Map<String, dynamic> resource) {
    final url = uuid();
    entries.add({'fullUrl': url, 'resource': resource});
    return url;
  }

  // Findings: the code says what, the value says present or absent.
  final findingRefs = <String>[];
  for (final f in r.coded) {
    final c = conceptsById[f.conceptId];
    if (c == null) continue;
    findingRefs.add(add({
      'resourceType': 'Observation',
      'status': 'final',
      'category': [
        {
          'coding': [
            {'system': 'http://terminology.hl7.org/CodeSystem/observation-category', 'code': 'survey', 'display': 'Survey'},
          ],
        },
      ],
      'code': {
        if (c.snomed != null)
          'coding': [
            {'system': snomed, 'code': c.snomed, 'display': c.en},
          ],
        'text': c.label(l),
      },
      'subject': {'reference': patientRef},
      'effectiveDateTime': when,
      'valueCodeableConcept': {
        'coding': [
          f.present
              ? {'system': snomed, 'code': '52101004', 'display': 'Present'}
              : {'system': snomed, 'code': '2667000', 'display': 'Absent'},
        ],
        'text': f.present ? l.pick('Presente', 'Present') : l.pick('Ausente', 'Absent'),
      },
      if (f.quote.isNotEmpty)
        'note': [
          {'text': l.pick('Nas palavras do doente: «${f.quote}»', 'In the patient\'s words: "${f.quote}"')},
        ],
    }));
  }

  final flagRefs = [
    for (final f in r.redFlags)
      add({
        'resourceType': 'Flag',
        'status': 'active',
        'code': {'text': '${f.emergency ? l.pick('EMERGENTE', 'EMERGENCY') : l.pick('URGENTE', 'URGENT')}: ${f.label}'},
        'subject': {'reference': patientRef},
        'period': {'start': when},
      }),
  ];

  final conditionRefs = [
    for (final h in r.hypotheses)
      add({
        'resourceType': 'Condition',
        'clinicalStatus': {
          'coding': [
            {'system': 'http://terminology.hl7.org/CodeSystem/condition-clinical', 'code': 'active'},
          ],
        },
        // Suggested by the rules, never confirmed by them.
        'verificationStatus': {
          'coding': [
            {'system': 'http://terminology.hl7.org/CodeSystem/condition-ver-status', 'code': 'provisional'},
          ],
        },
        'code': {'text': h},
        'subject': {'reference': patientRef},
        'recordedDate': when,
        'note': [
          {'text': l.pick('Hipótese de apoio à decisão; o diagnóstico é do médico.', "Decision-support hypothesis; the diagnosis is the clinician's.")},
        ],
      }),
  ];

  Map<String, dynamic> section(String title, List<String> lines, {List<String> refs = const []}) => {
        'title': title,
        'text': narrative(lines.isEmpty ? ['—'] : lines),
        if (refs.isNotEmpty) 'entry': [for (final ref in refs) {'reference': ref}],
      };

  final composition = {
    'resourceType': 'Composition',
    'status': 'final',
    'type': {
      'coding': [
        r.kind == ReportKind.consultation
            ? {'system': 'http://loinc.org', 'code': '11488-4', 'display': 'Consult note'}
            : {'system': 'http://loinc.org', 'code': '34109-9', 'display': 'Note'},
      ],
      'text': r.kindLabel(l),
    },
    'subject': {'reference': patientRef},
    'date': when,
    'author': [
      {'display': l.pick('SymptomBridge (demonstração), revisto pelo médico', 'SymptomBridge (demo), reviewed by the clinician')},
    ],
    'title': '${l.pick('Relatório clínico', 'Clinical report')} · ${r.kindLabel(l)}',
    'section': [
      section(l.pick('Sinais de alarme', 'Red flags'), [for (final f in r.redFlags) '${f.label}. ${f.action}'], refs: flagRefs),
      section(l.pick('Queixas', 'Complaints'), r.complaints, refs: findingRefs),
      section(l.pick('Dados', 'Details'), [for (final f in r.facts) '${f.$1}: ${f.$2}']),
      section(l.pick('Nega', 'Denies'), r.denied),
      section(l.pick('Hipóteses sugeridas (apoio à decisão)', 'Suggested hypotheses (decision support)'), r.hypotheses, refs: conditionRefs),
      section(l.pick('Exames a considerar', 'Tests to consider'), r.tests),
      section(l.pick('Tratamento habitual (orientação geral, sem doses)', 'Usual treatment (general guidance, no doses)'), r.treatment),
      section(l.pick('Avaliação do médico', "Clinician's assessment"), [if (r.assessment.trim().isNotEmpty) r.assessment.trim()]),
      section(l.pick('Plano', 'Plan'), [if (r.plan.trim().isNotEmpty) r.plan.trim()]),
      section(l.pick('Transcrição', 'Transcript'), r.transcript.split('\n')),
    ],
  };

  final patient = {
    'resourceType': 'Patient',
    if (p.healthNumber != null)
      'identifier': [
        // A real deployment would use the national health number's system.
        {'system': 'urn:symptombridge:demo:health-number', 'value': p.healthNumber},
      ],
    'name': [
      {'text': p.name},
    ],
    if (p.birthYear != null) 'birthDate': '${p.birthYear}',
  };

  return const JsonEncoder.withIndent('  ').convert({
    'resourceType': 'Bundle',
    'type': 'document',
    'identifier': {'system': 'urn:symptombridge:demo:report', 'value': r.id},
    'timestamp': when,
    'entry': [
      {'fullUrl': uuid(), 'resource': composition},
      {'fullUrl': patientRef, 'resource': patient},
      ...entries,
    ],
  });
}
