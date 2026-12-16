import 'concepts.dart';
import 'extractor.dart';
import 'lang.dart';

/// The patient's story as a clinician would write it up: who, the main
/// complaint, since when, how bad, what goes with it, the background and
/// what was already ruled out. Patients tell it out of order and in pieces;
/// models (and doctors) do much better with it in this shape.
List<(String, String)> patientStory(Extraction e, Lang l) {
  List<String> labels(Iterable<Finding> fs) => [for (final f in fs) f.concept.label(l)];
  final present = e.present.toList();
  final complaints = labels(present.where((f) => f.concept.kind == Kind.symptom));
  final features = labels(present.where((f) => f.concept.kind == Kind.modifier));
  final background = labels(present.where((f) => f.concept.kind == Kind.history));
  final denied = labels(e.absent);

  final who = [
    if (e.sex != null) e.sex == Sex.female ? l.pick('Mulher', 'Woman') : l.pick('Homem', 'Man'),
    if (e.age != null) l.pick('${e.age} anos', '${e.age} years old'),
  ].join(', ');

  return [
    if (who.isNotEmpty) (l.pick('Quem', 'Who'), who),
    if (complaints.isNotEmpty) (l.pick('Queixa principal', 'Main complaint'), complaints.take(2).join(', ')),
    if (complaints.length > 2) (l.pick('Também refere', 'Also'), complaints.skip(2).join(', ')),
    if (e.durations.isNotEmpty) (l.pick('Desde', 'Since'), e.durations.join(' · ')),
    if (e.severity != null) (l.pick('Intensidade', 'Severity'), '${e.severity}/10'),
    if (e.temperature != null) (l.pick('Temperatura', 'Temperature'), '${e.temperature!.toStringAsFixed(1)} °C'),
    if (features.isNotEmpty) (l.pick('Características', 'Features'), features.join(', ')),
    if (background.isNotEmpty) (l.pick('Antecedentes', 'Background'), background.join(', ')),
    if (denied.isNotEmpty) (l.pick('Já excluído', 'Ruled out'), denied.join(', ')),
  ];
}
