import 'concepts.dart';
import 'lang.dart';

/// Where in the body a complaint belongs, to see when one patient's
/// complaints keep crossing systems over time. Only complaints: modifiers
/// ("goes to the arm") and history ("had cancer") have no system here.
enum BodySystem {
  cardiovascular('Cardiovascular', 'Cardiovascular'),
  neurological('Neurological', 'Neurológico'),
  respiratory('Respiratory', 'Respiratório'),
  digestive('Digestive', 'Digestivo'),
  urinary('Urinary', 'Urinário'),
  musculoskeletal('Musculoskeletal', 'Músculo-esquelético'),
  skin('Skin', 'Pele'),
  general('General', 'Geral'),
  mental('Mental health', 'Saúde mental');

  const BodySystem(this.en, this.pt);
  final String en, pt;
  String label(Lang l) => l.pick(pt, en);
}

const _systems = <String, BodySystem>{
  'chest_pain': BodySystem.cardiovascular, 'palpitations': BodySystem.cardiovascular, 'syncope': BodySystem.cardiovascular,
  'leg_swelling': BodySystem.cardiovascular, 'orthopnea': BodySystem.cardiovascular,
  'headache': BodySystem.neurological, 'dizziness': BodySystem.neurological, 'tingling': BodySystem.neurological,
  'face_droop': BodySystem.neurological, 'limb_weakness': BodySystem.neurological, 'speech_difficulty': BodySystem.neurological,
  'confusion': BodySystem.neurological, 'photophobia': BodySystem.neurological, 'saddle_numbness': BodySystem.neurological,
  'bladder_bowel': BodySystem.neurological,
  'dyspnea': BodySystem.respiratory, 'wheeze': BodySystem.respiratory, 'cough': BodySystem.respiratory, 'sputum': BodySystem.respiratory,
  'hemoptysis': BodySystem.respiratory, 'sore_throat': BodySystem.respiratory, 'runny_nose': BodySystem.respiratory,
  'abdominal_pain': BodySystem.digestive, 'heartburn': BodySystem.digestive, 'nausea': BodySystem.digestive,
  'vomiting': BodySystem.digestive, 'diarrhea': BodySystem.digestive, 'melena': BodySystem.digestive, 'hematemesis': BodySystem.digestive,
  'flank_pain': BodySystem.urinary, 'blood_urine': BodySystem.urinary, 'dysuria': BodySystem.urinary, 'frequency': BodySystem.urinary,
  'low_back_pain': BodySystem.musculoskeletal, 'neck_pain': BodySystem.musculoskeletal, 'knee_pain': BodySystem.musculoskeletal,
  'shoulder_pain': BodySystem.musculoskeletal, 'joint_swelling': BodySystem.musculoskeletal, 'myalgia': BodySystem.musculoskeletal,
  'rash': BodySystem.skin, 'swelling_face_throat': BodySystem.skin,
  'fever': BodySystem.general, 'chills': BodySystem.general, 'fatigue': BodySystem.general, 'weight_loss': BodySystem.general,
  'sweating': BodySystem.general,
  'anxiety': BodySystem.mental, 'suicidal': BodySystem.mental,
};

BodySystem? systemOf(String conceptId) => _systems[conceptId];

/// One visit as the pattern rule needs it: when, and what the patient had.
class Visit {
  const Visit(this.at, this.present);
  final DateTime at;
  final Set<String> present;
}

/// Complaints that keep coming back, or keep crossing body systems, over
/// months. The slow diagnoses (autoimmune, neurological, the "invisible"
/// ones) look like this: no single visit is alarming, the story is.
class PatternAlert {
  const PatternAlert({required this.visits, required this.months, required this.systems, required this.recurring, required this.crossing});

  /// The complaints crossed [minSystems] body systems over enough visits.
  final bool crossing;

  /// Visits in the window, and the months between the first and the last.
  final int visits;
  final int months;

  /// Every body system the complaints touched, most visits first.
  final List<BodySystem> systems;

  /// Complaints in at least [recurringVisits] visits, most frequent first.
  final List<Concept> recurring;

  String text(Lang l) {
    final parts = <String>[
      l.pick('$visits consultas em $months ${months == 1 ? 'mês' : 'meses'}', '$visits visits in $months month${months == 1 ? '' : 's'}'),
      if (crossing)
        l.pick('queixas em ${systems.length} sistemas (${systems.map((s) => s.label(l).toLowerCase()).join(', ')})',
            'complaints in ${systems.length} body systems (${systems.map((s) => s.label(l).toLowerCase()).join(', ')})'),
      if (recurring.isNotEmpty)
        l.pick('repetem-se: ${recurring.map((c) => c.label(l).toLowerCase()).join(', ')}',
            'recurring: ${recurring.map((c) => c.label(l).toLowerCase()).join(', ')}'),
    ];
    // Crossing systems points at one cause behind them; one complaint that
    // keeps coming back points at why it does.
    return '${parts.join('; ')}. ${crossing ? l.pick(
        'Considerar uma causa comum (por exemplo, doença autoimune) e referenciação.',
        'Consider a common cause (for example, autoimmune disease) and referral.',
      ) : l.pick(
        'Considerar uma causa subjacente e referenciação.',
        'Consider an underlying cause and referral.',
      )}';
  }
}

const minVisits = 3;

/// Crossing systems needs more visits than repeating one complaint: a cold, a
/// sore back and a urine infection in a year is ordinary.
const minVisitsForSystems = 4;
const minSystems = 3;
const recurringVisits = 3;

/// A deliberately simple rule, easy to audit: at least [minVisits] visits in
/// the last [windowMonths] months, and either the same complaint in
/// [recurringVisits] of them or, over [minVisitsForSystems] visits,
/// complaints across [minSystems] body systems. It points the clinician at the whole story; it diagnoses nothing.
PatternAlert? longitudinalPattern(List<Visit> visits, {DateTime? now, int windowMonths = 18}) {
  final today = now ?? DateTime.now();
  final since = DateTime(today.year, today.month - windowMonths, today.day);
  final recent = visits.where((v) => !v.at.isBefore(since)).toList()..sort((a, b) => a.at.compareTo(b.at));
  if (recent.length < minVisits) return null;

  final counts = <String, int>{};
  final systemVisits = <BodySystem, int>{};
  for (final v in recent) {
    final complaints = v.present.where((id) => _systems.containsKey(id)).toSet();
    for (final id in complaints) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    for (final s in complaints.map(systemOf).whereType<BodySystem>().toSet()) {
      systemVisits[s] = (systemVisits[s] ?? 0) + 1;
    }
  }
  final recurring = (counts.entries.where((e) => e.value >= recurringVisits).toList()..sort((a, b) => b.value.compareTo(a.value)))
      .map((e) => conceptsById[e.key]!)
      .toList();
  final crossing = recent.length >= minVisitsForSystems && systemVisits.length >= minSystems;
  if (recurring.isEmpty && !crossing) return null;

  final first = recent.first.at, last = recent.last.at;
  final months = (last.year - first.year) * 12 + last.month - first.month;
  return PatternAlert(
    visits: recent.length,
    months: months < 1 ? 1 : months,
    systems: (systemVisits.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList(),
    recurring: recurring,
    crossing: crossing,
  );
}
