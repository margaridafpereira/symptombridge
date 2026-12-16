import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:symptom_engine/symptom_engine.dart' show BodySystem, Lang, PatternAlert, conceptsById, systemOf;

import '../lang.dart';
import '../session.dart';
import '../theme.dart';
import '../clinician/access.dart';
import 'audit.dart';
import 'fhir.dart';
import 'files.dart';
import 'records.dart';

/// Asks who the patient is. The patient fills it in at the end of the
/// pre-visit; the clinician can also pick someone already on file.
Future<Patient?> askPatient(BuildContext context, {required Lang lang, bool clinician = false, Patient? initial}) =>
    showDialog<Patient>(
      context: context,
      builder: (_) => _PatientDialog(lang: lang, clinician: clinician, initial: initial),
    );

class _PatientDialog extends StatefulWidget {
  const _PatientDialog({required this.lang, required this.clinician, this.initial});
  final Lang lang;
  final bool clinician;
  final Patient? initial;

  @override
  State<_PatientDialog> createState() => _PatientDialogState();
}

class _PatientDialogState extends State<_PatientDialog> {
  /// The name field belongs to the Autocomplete; kept here to read it.
  TextEditingController? _name;
  late final _number = TextEditingController(text: widget.initial?.healthNumber);
  late final _year = TextEditingController(text: widget.initial?.birthYear?.toString());
  String? _error;

  void _submit() {
    final l = widget.lang;
    final name = (_name?.text ?? '').trim();
    final year = int.tryParse(_year.text.trim());
    final now = DateTime.now().year;
    if (name.length < 2) {
      setState(() => _error = l.pick('Escreva o nome.', 'Please write the name.'));
      return;
    }
    if (_year.text.trim().isNotEmpty && (year == null || year < now - 120 || year > now)) {
      setState(() => _error = l.pick('Ano de nascimento inválido.', 'Invalid birth year.'));
      return;
    }
    // A pre-visit goes to the family doctor; a clinician who opens a record looks after that patient.
    final team = [widget.clinician ? (ClinicianAccess.instance.current ?? familyDoctor).id : familyDoctor.id];
    Navigator.pop(context, Records.instance.findOrCreate(name: name, healthNumber: _number.text, birthYear: year, careTeam: team));
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lang;
    final known = widget.clinician ? Records.instance.patients : const <Patient>[];
    InputDecoration deco(String label, {String? hint}) => InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        );
    return AlertDialog(
      title: Text(widget.clinician ? l.pick('Doente', 'Patient') : l.pick('Para o médico saber quem é', 'So the doctor knows who you are')),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (known.isNotEmpty) ...[
            Text(l.pick('Escolha um doente já registado ou escreva um novo.', 'Pick a patient on file or enter a new one.'),
                style: const TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: 12),
          ],
          Autocomplete<Patient>(
            initialValue: TextEditingValue(text: widget.initial?.name ?? ''),
            displayStringForOption: (p) => p.name,
            optionsBuilder: (v) {
              final q = v.text.trim().toLowerCase();
              if (q.isEmpty) return const Iterable<Patient>.empty();
              return known.where((p) => p.name.toLowerCase().contains(q) || (p.healthNumber ?? '').contains(q));
            },
            onSelected: (p) => Navigator.pop(context, p),
            fieldViewBuilder: (context, controller, focus, onSubmit) {
              _name = controller;
              return TextField(
                controller: controller,
                focusNode: focus,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: deco(l.pick('Nome', 'Name')),
              );
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _number,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
            decoration: deco(l.pick('N.º de utente (opcional)', 'Health number (optional)')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onSubmitted: (_) => _submit(),
            decoration: deco(l.pick('Ano de nascimento (opcional)', 'Birth year (optional)'), hint: '1980'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: C.alarm)),
          ],
          const SizedBox(height: 12),
          Text(
            l.pick('Demonstração: os dados ficam só neste browser. Use nomes fictícios.',
                'Demo: the data stays in this browser only. Use made-up names.'),
            style: const TextStyle(color: C.muted, fontSize: 12),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.pick('Cancelar', 'Cancel'))),
        FilledButton(onPressed: _submit, child: Text(l.pick('Continuar', 'Continue'))),
      ],
    );
  }
}

/// The report at the end of a consultation: what was found is filled in from
/// the conversation, the clinician writes the assessment and the plan, and it
/// goes into the patient's history.
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.session, this.patient, this.report})
      : assert(session != null || report != null);

  /// A new report from this consultation…
  final Session? session;
  final Patient? patient;

  /// …or an existing one, to add to the assessment or plan.
  final ClinicalReport? report;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late Patient? _patient = widget.patient ?? (widget.report == null ? null : Records.instance.patient(widget.report!.patientId));
  late ClinicalReport _draft = widget.report ??
      ClinicalReport.fromSession(widget.session!, patientId: _patient?.id ?? '', kind: ReportKind.consultation);
  late final _assessment = TextEditingController(text: _draft.assessment);
  late final _plan = TextEditingController(text: _draft.plan);

  Future<void> _pickPatient() async {
    final p = await askPatient(context, lang: _draft.lang, clinician: true, initial: _patient);
    if (p != null) setState(() => _patient = p);
  }

  Future<void> _save() async {
    if (_patient == null) await _pickPatient();
    final p = _patient;
    if (p == null || !mounted) return;
    final saved = ClinicalReport(
      id: _draft.id,
      patientId: p.id,
      kind: _draft.kind,
      createdAt: _draft.createdAt,
      lang: _draft.lang,
      transcript: _draft.transcript,
      complaints: _draft.complaints,
      denied: _draft.denied,
      facts: _draft.facts,
      redFlags: _draft.redFlags,
      hypotheses: _draft.hypotheses,
      tests: _draft.tests,
      treatment: _draft.treatment,
      coded: _draft.coded,
      assessment: _assessment.text,
      plan: _plan.text,
    );
    Records.instance.saveReport(saved);
    Audit.instance.log('save_report', patientId: p.id);
    _draft = saved;
    final l = _draft.lang;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(l.pick('Relatório guardado no histórico de ${p.name}.', "Report saved to ${p.name}'s history.")),
    ));
    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => PatientScreen(patientId: p.id)));
  }

  @override
  Widget build(BuildContext context) {
    final l = _draft.lang;
    final p = _patient;
    return Scaffold(
      appBar: AppBar(title: Text(l.pick('Relatório clínico', 'Clinical report'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Card(
              elevation: 0,
              color: C.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.line)),
              child: ListTile(
                leading: const Icon(Icons.person_outline, color: C.primary),
                title: Text(p?.name ?? l.pick('Escolher o doente', 'Choose the patient'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(p == null
                    ? l.pick('O relatório fica no histórico deste doente.', "The report goes into this patient's history.")
                    : _patientLine(p, l, _draft.createdAt)),
                trailing: TextButton(onPressed: _pickPatient, child: Text(p == null ? l.pick('Escolher', 'Choose') : l.pick('Mudar', 'Change'))),
              ),
            ),
            const SizedBox(height: 16),
            ReportBody(report: _draft, showNotes: false),
            const SizedBox(height: 8),
            Text(l.pick('Avaliação do médico', "Clinician's assessment"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            TextField(
              controller: _assessment,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                hintText: l.pick('Exame objetivo, diagnóstico de trabalho…', 'Examination, working diagnosis…'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Text(l.pick('Plano', 'Plan'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            TextField(
              controller: _plan,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                hintText: l.pick('Exames pedidos, tratamento, reavaliação…', 'Tests ordered, treatment, follow-up…'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.save_outlined),
              label: Text(l.pick('Guardar no histórico', 'Save to history')),
              onPressed: _save,
            ),
            const SizedBox(height: 16),
            Text(
              l.pick('As hipóteses são sugestões das regras; o diagnóstico é do médico.',
                  'The hypotheses are suggestions from the rules; the diagnosis is the clinician\'s.'),
              style: const TextStyle(color: C.muted, fontSize: 12),
            ),
          ]),
        ),
      ),
    );
  }
}

String _patientLine(Patient p, Lang l, DateTime at) => [
      if (p.healthNumber != null) '${l.pick('N.º utente', 'Health no.')} ${p.healthNumber}',
      if (p.birthYear != null) l.pick('${p.ageOn(at)} anos', '${p.ageOn(at)} years'),
    ].join(' · ');

/// The parts of a report that come from the conversation, read-only.
class ReportBody extends StatelessWidget {
  const ReportBody({super.key, required this.report, this.showNotes = true});
  final ClinicalReport report;
  final bool showNotes;

  @override
  Widget build(BuildContext context) {
    final l = report.lang;
    Widget section(String title, List<Widget> children) => children.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              ...children,
            ]),
          );
    Widget line(String text, {IconData icon = Icons.circle, Color color = C.muted, double size = 6}) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 6, right: 8), child: Icon(icon, size: size, color: color)),
            Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final f in report.redFlags)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: (f.emergency ? C.alarm : C.urgent).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: f.emergency ? C.alarm : C.urgent),
          ),
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: '${f.emergency ? l.pick('EMERGENTE', 'EMERGENCY') : l.pick('URGENTE', 'URGENT')}  ',
                style: TextStyle(fontWeight: FontWeight.w800, color: f.emergency ? C.alarm : C.urgent)),
            TextSpan(text: f.label, style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: '\n${f.action}'),
          ])),
        ),
      section(l.pick('Queixas', 'Complaints'), [for (final c in report.complaints) line(c)]),
      section(l.pick('Dados', 'Details'), [for (final f in report.facts) line('${f.$1}: ${f.$2}')]),
      section(l.pick('Nega', 'Denies'), [for (final d in report.denied) line(d)]),
      section(l.pick('Hipóteses sugeridas', 'Suggested hypotheses'), [for (final h in report.hypotheses) line(h)]),
      section(l.pick('Exames a considerar', 'Tests to consider'), [for (final t in report.tests) line(t)]),
      section(l.pick('Tratamento habitual (orientação geral, sem doses)', 'Usual treatment (general guidance, no doses)'),
          [for (final t in report.treatment) line(t)]),
      if (showNotes) ...[
        section(l.pick('Avaliação do médico', "Clinician's assessment"),
            [if (report.assessment.trim().isNotEmpty) Text(report.assessment.trim(), style: const TextStyle(height: 1.4))]),
        section(l.pick('Plano', 'Plan'), [if (report.plan.trim().isNotEmpty) Text(report.plan.trim(), style: const TextStyle(height: 1.4))]),
      ],
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(l.pick('Transcrição', 'Transcript'), style: const TextStyle(fontWeight: FontWeight.w700)),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SelectableText(report.transcript.isEmpty ? '—' : report.transcript, style: const TextStyle(height: 1.5)),
          ),
        ],
      ),
    ]);
  }
}

/// Everyone on file, most recently seen first.
class PatientsScreen extends StatefulWidget {
  const PatientsScreen({super.key});

  @override
  State<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends State<PatientsScreen> {
  String _query = '';

  void _export() {
    final now = DateTime.now();
    final stamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    downloadText('symptombridge-historico-$stamp.json', Records.instance.exportJson());
    Audit.instance.log('export_history');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.tr(
          'Histórico exportado. O ficheiro tem dados de saúde: guarde-o num sítio seguro.',
          'History exported. The file holds health data: keep it somewhere safe.',
        )),
      ));
  }

  Future<void> _import() async {
    final l = context.lang;
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      final raw = await pickTextFile();
      if (raw == null) return;
      final n = Records.instance.importJson(raw);
      Audit.instance.log('import_history', detail: '${n.patients} + ${n.reports}');
      message = n.patients + n.reports == 0
          ? l.pick('Nada de novo: tudo o que o ficheiro tem já estava neste browser.',
              'Nothing new: everything in the file was already in this browser.')
          : l.pick('Importados ${n.patients} doente(s) e ${n.reports} registo(s).',
              'Imported ${n.patients} patient(s) and ${n.reports} record(s).');
    } on FormatException {
      message = l.pick('Este ficheiro não é um histórico do SymptomBridge.', "This file isn't a SymptomBridge history.");
    } catch (_) {
      message = l.pick('Não foi possível ler o ficheiro.', "Couldn't read the file.");
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Emergency ("break-glass") access: every patient, with a reason, logged.
  Future<void> _breakGlass() async {
    final l = context.lang;
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.pick('Acesso de emergência', 'Emergency access')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l.pick('Dá acesso a todos os doentes até sair. O motivo e cada acesso ficam registados.',
              'Opens every patient until you sign out. The reason and every access are logged.')),
          const SizedBox(height: 12),
          TextField(
            controller: reason,
            autofocus: true,
            decoration: InputDecoration(labelText: l.pick('Motivo', 'Reason'), border: const OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.pick('Cancelar', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.alarm),
            onPressed: () => Navigator.pop(context, reason.text.trim().isNotEmpty),
            child: Text(l.pick('Abrir', 'Open')),
          ),
        ],
      ),
    );
    if (ok == true) setState(() => ClinicianAccess.instance.startBreakGlass(reason.text.trim()));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Doentes', 'Patients')), actions: [
          IconButton(
            tooltip: context.tr('Importar histórico (JSON)', 'Import history (JSON)'),
            icon: const Icon(Icons.upload_file_outlined),
            onPressed: _import,
          ),
          ListenableBuilder(
            listenable: Records.instance,
            builder: (context, _) => IconButton(
              tooltip: context.tr('Exportar histórico (JSON)', 'Export history (JSON)'),
              icon: const Icon(Icons.download_outlined),
              onPressed: Records.instance.patients.isEmpty ? null : _export,
            ),
          ),
          if (!ClinicianAccess.instance.breakGlass)
            IconButton(
              tooltip: context.tr('Acesso de emergência a todos os doentes', 'Emergency access to every patient'),
              icon: const Icon(Icons.lock_open_outlined),
              onPressed: _breakGlass,
            ),
          const LangButton(),
        ]),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListenableBuilder(
              listenable: Records.instance,
              builder: (context, _) {
                final q = _query.toLowerCase();
                final access = ClinicianAccess.instance;
                final everyone = Records.instance.patients;
                // Only the patients in this clinician's care, unless emergency access is on.
                final all = everyone.where(access.canSee).toList();
                final hidden = everyone.length - all.length;
                final shown = all.where((p) => p.name.toLowerCase().contains(q) || (p.healthNumber ?? '').contains(q)).toList();
                return ListView(padding: const EdgeInsets.all(20), children: [
                  if (access.breakGlass)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.alarm.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10), border: Border.all(color: C.alarm)),
                      child: Text(context.tr('Acesso de emergência ativo: vê todos os doentes, e cada acesso fica registado.',
                          'Emergency access on: every patient is visible, and every access is logged.'),
                          style: const TextStyle(color: C.alarm, fontWeight: FontWeight.w600)),
                    )
                  else if (hidden > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        context.tr('A mostrar os doentes ao seu cuidado. $hidden doente(s) de outras equipas não aparecem.',
                            'Showing the patients in your care. $hidden patient(s) of other care teams are hidden.'),
                        style: const TextStyle(color: C.muted, fontSize: 13),
                      ),
                    ),
                  TextField(
                    onChanged: (v) => setState(() => _query = v.trim()),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: context.tr('Procurar por nome ou n.º de utente', 'Search by name or health number'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (all.isEmpty)
                    Text(
                      context.tr(
                        'Ainda não há doentes. Aparecem quando um doente envia a pré-consulta ou quando guarda o relatório de uma consulta.',
                        'No patients yet. They appear when a patient sends the pre-visit answers or when you save a consultation report.',
                      ),
                      style: const TextStyle(color: C.muted),
                    ),
                  for (final p in shown) _PatientTile(patient: p),
                ]);
              },
            ),
          ),
        ),
      );
}

class _PatientTile extends StatelessWidget {
  const _PatientTile({required this.patient});
  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final reports = Records.instance.reportsFor(patient.id);
    final last = reports.firstOrNull;
    final l = context.lang;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.line)),
      child: ListTile(
        leading: Icon(last?.emergency ?? false ? Icons.warning_amber_rounded : Icons.person_outline,
            color: last?.emergency ?? false ? C.alarm : C.primary),
        title: Text(patient.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          _patientLine(patient, l, DateTime.now()),
          l.pick('${reports.length} registo(s)', '${reports.length} record(s)'),
          if (last != null) l.pick('último: ${formatDate(last.createdAt)}', 'last: ${formatDate(last.createdAt)}'),
        ].where((s) => s.isNotEmpty).join(' · ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Audit.instance.log('open_record', patientId: patient.id);
          Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PatientScreen(patientId: patient.id)));
        },
      ),
    );
  }
}

/// One patient's history: every pre-visit and consultation, newest first.
class PatientScreen extends StatelessWidget {
  const PatientScreen({super.key, required this.patientId});
  final String patientId;

  Future<void> _delete(BuildContext context, Patient p) async {
    final l = context.lang;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.pick('Apagar ${p.name}?', 'Delete ${p.name}?')),
        content: Text(l.pick('Apaga o doente e todos os relatórios deste browser.', 'Deletes the patient and every report from this browser.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.pick('Cancelar', 'Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: C.alarm),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l.pick('Apagar', 'Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.pop(context);
    Records.instance.deletePatient(p.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Records.instance,
        builder: (context, _) {
          final p = Records.instance.patient(patientId);
          final l = context.lang;
          if (p == null) return Scaffold(appBar: AppBar());
          final reports = Records.instance.reportsFor(p.id);
          // What keeps coming back across visits.
          final counts = <String, int>{};
          for (final r in reports) {
            for (final c in r.complaints.map((c) => c.split(' — ').first).toSet()) {
              counts[c] = (counts[c] ?? 0) + 1;
            }
          }
          final recurring = counts.entries.where((e) => e.value > 1).toList()..sort((a, b) => b.value.compareTo(a.value));
          return Scaffold(
            appBar: AppBar(title: Text(p.name), actions: [
              IconButton(
                tooltip: l.pick('Apagar doente', 'Delete patient'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, p),
              ),
            ]),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  Text(
                    [_patientLine(p, l, DateTime.now()), l.pick('desde ${formatDate(p.createdAt)}', 'since ${formatDate(p.createdAt)}')]
                        .where((s) => s.isNotEmpty)
                        .join(' · '),
                    style: const TextStyle(color: C.muted),
                  ),
                  if (recurring.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(l.pick('Queixas que se repetem', 'Recurring complaints'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final e in recurring) Chip(label: Text('${e.key} ×${e.value}')),
                    ]),
                  ],
                  if (Records.instance.patternFor(p.id) case final alert?) ...[
                    const SizedBox(height: 14),
                    PatternCard(alert: alert),
                  ],
                  if (reports.any((r) => r.coded.isNotEmpty)) ...[
                    const SizedBox(height: 18),
                    Text(l.pick('Linha do tempo de sintomas', 'Symptom timeline'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    _Timeline(reports: reports),
                  ],
                  const SizedBox(height: 18),
                  Text(l.pick('Histórico', 'History'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (reports.isEmpty) Text(l.pick('Sem registos.', 'No records.'), style: const TextStyle(color: C.muted)),
                  for (final r in reports) _ReportTile(report: r),
                ]),
              ),
            ),
          );
        },
      );
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report});
  final ClinicalReport report;

  @override
  Widget build(BuildContext context) {
    final l = context.lang;
    final r = report;
    final color = r.emergency ? C.alarm : (r.redFlags.isNotEmpty ? C.urgent : C.primary);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      color: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.line)),
      child: ListTile(
        leading: Icon(r.kind == ReportKind.consultation ? Icons.assignment_outlined : Icons.chat_outlined, color: color),
        title: Text('${r.kindLabel(l)} · ${formatDateTime(r.createdAt)}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          r.summary(),
          if (r.redFlags.isNotEmpty) r.redFlags.map((f) => f.label).join(' · '),
          if (r.assessment.trim().isNotEmpty) r.assessment.trim().split('\n').first,
        ].join('\n'), maxLines: 3, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ReportView(reportId: r.id, patientId: r.patientId))),
      ),
    );
  }
}

/// A saved report, read-only, with copy and edit.
class ReportView extends StatelessWidget {
  const ReportView({super.key, required this.reportId, required this.patientId});
  final String reportId;
  final String patientId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Records.instance,
        builder: (context, _) {
          final p = Records.instance.patient(patientId);
          final r = Records.instance.reportsFor(patientId).where((x) => x.id == reportId).firstOrNull;
          if (p == null || r == null) return Scaffold(appBar: AppBar());
          final l = r.lang;
          return Scaffold(
            appBar: AppBar(title: Text('${r.kindLabel(l)} · ${formatDate(r.createdAt)}'), actions: [
              IconButton(
                tooltip: l.pick('Copiar o relatório', 'Copy the report'),
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: r.toText(p)));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.pick('Relatório copiado.', 'Report copied.'))));
                },
              ),
              IconButton(
                tooltip: l.pick('Imprimir ou guardar em PDF', 'Print or save as PDF'),
                icon: const Icon(Icons.print_outlined),
                onPressed: () {
                  Audit.instance.log('print_report', patientId: p.id);
                  if (!printHtml(r.toHtml(p))) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(l.pick('O browser bloqueou a janela. Permita pop-ups para este site.',
                          'The browser blocked the window. Allow pop-ups for this site.')),
                    ));
                  }
                },
              ),
              IconButton(
                tooltip: l.pick('Exportar em FHIR (JSON)', 'Export as FHIR (JSON)'),
                icon: const Icon(Icons.data_object),
                onPressed: () {
                  final d = r.createdAt;
                  final day = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                  downloadText('relatorio-fhir-$day.json', reportToFhir(r, p), mime: 'application/fhir+json');
                  Audit.instance.log('export_fhir', patientId: p.id);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(
                      content: Text(l.pick('Relatório exportado em FHIR R4 (Bundle de documento).', 'Report exported as FHIR R4 (document Bundle).')),
                    ));
                },
              ),
              IconButton(
                tooltip: l.pick('Editar avaliação e plano', 'Edit assessment and plan'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ReportScreen(report: r))),
              ),
            ]),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(padding: const EdgeInsets.all(20), children: [
                  Text('${p.name}${_patientLine(p, l, r.createdAt).isEmpty ? '' : ' · ${_patientLine(p, l, r.createdAt)}'}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 16),
                  ReportBody(report: r),
                ]),
              ),
            ),
          );
        },
      );
}

/// A strip above the clinician's panel: what this patient had before.
class HistoryStrip extends StatelessWidget {
  const HistoryStrip({super.key, required this.patient, this.excludeReportId});
  final Patient patient;

  /// The pre-visit being looked at now is not "before".
  final String? excludeReportId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Records.instance,
        builder: (context, _) {
          final l = context.lang;
          final past = Records.instance.reportsFor(patient.id).where((r) => r.id != excludeReportId).toList();
          return Material(
            color: C.primary.withValues(alpha: 0.06),
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PatientScreen(patientId: patient.id))),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    const Icon(Icons.history, color: C.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        past.isEmpty
                            ? l.pick('${patient.name} · primeira vez', '${patient.name} · first visit')
                            : l.pick(
                                '${patient.name} · ${past.length} registo(s) anterior(es), último a ${formatDate(past.first.createdAt)}: ${past.first.summary()}',
                                '${patient.name} · ${past.length} earlier record(s), last on ${formatDate(past.first.createdAt)}: ${past.first.summary()}'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(l.pick('Histórico', 'History'), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                    const Icon(Icons.chevron_right, color: C.primary, size: 18),
                  ]),
                  // The pre-visit being looked at counts: it may be what completes the pattern.
                  if (Records.instance.patternFor(patient.id) case final alert?) ...[
                    const SizedBox(height: 8),
                    PatternCard(alert: alert, compact: true),
                  ],
                ]),
              ),
            ),
          );
        },
      );
}

/// Complaints that keep coming back, or keep crossing body systems, across
/// this patient's visits: the story no single visit shows.
class PatternCard extends StatelessWidget {
  const PatternCard({super.key, required this.alert, this.compact = false});
  final PatternAlert alert;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l = context.lang;
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: C.urgent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: C.urgent),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.timeline, color: C.urgent, size: compact ? 18 : 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: '${l.pick('Padrão ao longo do tempo', 'Pattern over time')}: ',
                style: const TextStyle(fontWeight: FontWeight.w800, color: C.urgent)),
            TextSpan(text: alert.text(l)),
            if (alert.tests(l).isNotEmpty) ...[
              TextSpan(text: '\n${l.pick('Para começar: ', 'To start with: ')}', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: alert.tests(l).join(', ')),
            ],
          ]), style: TextStyle(fontSize: compact ? 12.5 : 14, height: 1.35)),
        ),
      ]),
    );
  }
}

/// Every visit's complaints, newest first, each with its body system, so the
/// clinician sees the whole story at a glance.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.reports});
  final List<ClinicalReport> reports;

  static const _palette = <BodySystem, Color>{
    BodySystem.cardiovascular: Color(0xFFB3261E),
    BodySystem.neurological: Color(0xFF6750A4),
    BodySystem.respiratory: Color(0xFF00658E),
    BodySystem.digestive: Color(0xFF8B5000),
    BodySystem.urinary: Color(0xFF006A60),
    BodySystem.musculoskeletal: Color(0xFF3B6939),
    BodySystem.skin: Color(0xFFA0306A),
    BodySystem.general: Color(0xFF5F6368),
    BodySystem.mental: Color(0xFF7D5260),
  };

  @override
  Widget build(BuildContext context) {
    final l = context.lang;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in reports.where((r) => r.coded.isNotEmpty))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 92,
              child: Text(formatDate(r.createdAt), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in r.coded.where((c) => c.present))
                  if (systemOf(c.conceptId) case final s?)
                    Tooltip(
                      message: s.label(l),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _palette[s]!.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _palette[s]!.withValues(alpha: 0.5)),
                        ),
                        child: Text(conceptsById[c.conceptId]!.label(l), style: TextStyle(fontSize: 12.5, color: _palette[s])),
                      ),
                    ),
              ]),
            ),
          ]),
        ),
    ]);
  }
}
