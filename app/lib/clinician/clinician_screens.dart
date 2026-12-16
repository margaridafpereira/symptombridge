import 'package:symptom_engine/symptom_engine.dart' show Lang;
import 'package:flutter/material.dart';

import '../lang.dart';
import '../records/audit.dart';
import '../records/records.dart';
import '../records/records_screens.dart';
import '../screens/consult_screen.dart';
import '../screens/home.dart';
import '../theme.dart';
import 'access.dart';
import 'demo.dart';

/// Opens [destination] if a clinician is signed in, otherwise asks for the
/// code first. Every route to the clinician's screen goes through here.
Future<void> openClinicianArea(BuildContext context, {Widget? destination}) async {
  final target = destination ?? const ClinicianHome();
  if (ClinicianAccess.instance.signedIn) {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => target));
    return;
  }
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ClinicianSignIn(then: target)));
}

class ClinicianSignIn extends StatefulWidget {
  const ClinicianSignIn({super.key, required this.then});
  final Widget then;

  @override
  State<ClinicianSignIn> createState() => _ClinicianSignInState();
}

class _ClinicianSignInState extends State<ClinicianSignIn> {
  final _code = TextEditingController();
  bool _wrong = false;

  void _submit() {
    if (ClinicianAccess.instance.signIn(_code.text)) {
      Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => widget.then));
    } else {
      setState(() => _wrong = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(context.tr('Área do profissional de saúde', 'Healthcare professionals')),
          actions: const [LangButton()],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
              const Icon(Icons.badge_outlined, size: 48, color: C.primary),
              const SizedBox(height: 16),
              Text(context.tr('Só para profissionais de saúde', 'For healthcare professionals only'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Aqui estão os sinais de alarme, as hipóteses e o histórico dos doentes. Num hospital, '
                      'entraria com a sua conta institucional.',
                  "Red flags, hypotheses and patient history live here. In a hospital, you'd sign in with your "
                      'institutional account.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.muted, height: 1.4),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _code,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: context.tr('Código de acesso', 'Access code'),
                  errorText: _wrong ? context.tr('Código errado.', 'Wrong code.') : null,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(onPressed: _submit, child: Text(context.tr('Entrar', 'Sign in'))),
              const SizedBox(height: 20),
              // Anyone trying the demo gets in with one tap, as one of two
              // made-up clinicians who each see only their own patients.
              for (final c in demoClinicians) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: Text(context.tr('Demonstração: entrar como ${c.name(Lang.pt)} (${c.role(Lang.pt)})',
                      'Demo: sign in as ${c.name(Lang.en)} (${c.role(Lang.en).toLowerCase()})')),
                  onPressed: () {
                    ClinicianAccess.instance.signInAs(c);
                    Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => widget.then));
                  },
                ),
                const SizedBox(height: 8),
              ],
              Text(
                context.tr('O código ${ClinicianAccess.demoCode} entra como médica de família.',
                    'The code ${ClinicianAccess.demoCode} signs in as the family doctor.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.muted, fontSize: 12),
              ),
            ]),
          ),
        ),
      );
}

class ClinicianHome extends StatelessWidget {
  const ClinicianHome({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(ClinicianAccess.instance.current?.name(context.lang) ?? context.tr('Área do profissional', 'Clinician area')),
          actions: [
            const LangButton(),
            TextButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(context.tr('Sair', 'Sign out')),
              onPressed: () {
                ClinicianAccess.instance.signOut();
                // Back to the home screen whatever came before: opened with
                // ?demo, the clinician area is the first screen, so popping
                // to it would leave the clinician's screen on display.
                Navigator.pushAndRemoveUntil(context, MaterialPageRoute<void>(builder: (_) => const HomeScreen()), (_) => false);
              },
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListenableBuilder(
              listenable: Inbox.instance,
              builder: (context, _) {
                // Only the pre-visits of patients in this clinician's care.
                final access = ClinicianAccess.instance;
                final items = [
                  for (final i in Inbox.instance.items)
                    if (access.canSee(i.patient == null ? null : Records.instance.patient(i.patient!.id))) i,
                ];
                return ListView(padding: const EdgeInsets.all(20), children: [
                  Material(
                    color: C.primary,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ConsultScreen())),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(children: [
                          const Icon(Icons.medical_services_outlined, color: Colors.white, size: 30),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(context.tr('Nova consulta', 'New consultation'),
                                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 4),
                              Text(
                                  context.tr('Ouvir a conversa com o doente e ver o painel ao vivo.',
                                      'Listen to the conversation with the patient and follow the live panel.'),
                                  style: const TextStyle(color: Colors.white70)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    color: C.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.line)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      leading: const Icon(Icons.folder_shared_outlined, color: C.primary, size: 30),
                      title: Text(context.tr('Doentes e histórico', 'Patients and history'),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      subtitle: Text(context.tr('Pré-consultas e relatórios de cada doente.', "Each patient's pre-visits and reports.")),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PatientsScreen())),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 0,
                    color: C.surface,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: C.line)),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      leading: const Icon(Icons.manage_search, color: C.primary, size: 30),
                      title: Text(context.tr('Registo de acessos', 'Access log'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      subtitle: Text(context.tr('Quem abriu o quê, e o uso do modelo de IA.', 'Who opened what, and use of the AI model.')),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AuditScreen())),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // First tap: the demo's own patients. Every tap after: three new
                  // ones, different each time, until the list runs out.
                  OutlinedButton.icon(
                    icon: const Icon(Icons.science_outlined),
                    label: Text(demoLoaded()
                        ? context.tr('Mais exemplos (demonstração)', 'More examples (demo)')
                        : context.tr('Preencher com exemplos (demonstração)', 'Fill in with examples (demo)')),
                    onPressed: () {
                      final l = context.lang;
                      final String message;
                      if (!demoLoaded()) {
                        loadDemo(l);
                        message = l.pick('Doentes fictícios carregados: pré-consultas à espera (uma emergente) e histórico para consultar.',
                            'Made-up patients loaded: pre-visits waiting (one an emergency) and history to browse.');
                      } else {
                        final added = loadMoreExamples(l);
                        message = added.isEmpty
                            ? l.pick('Já estão aqui todos os exemplos.', 'Every example is already here.')
                            : l.pick('Novos doentes: ${added.join(', ')}.', 'New patients: ${added.join(', ')}.');
                      }
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(content: Text(message)));
                    },
                  ),
                  const SizedBox(height: 24),
                  Row(children: [
                    Flexible(
                      child: Text(context.tr('Pré-consultas recebidas', 'Pre-visit answers received'),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    if (items.isNotEmpty)
                      CircleAvatar(radius: 11, backgroundColor: C.primary,
                          child: Text('${items.length}', style: const TextStyle(color: Colors.white, fontSize: 12))),
                  ]),
                  const SizedBox(height: 4),
                  Text(context.tr('As que têm sinais de alarme aparecem primeiro.', 'Those with red flags come first.'),
                      style: const TextStyle(color: C.muted, fontSize: 13)),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
                      child: Text(
                        context.tr(
                          'Ainda não chegou nenhuma. Para experimentar: carregue em "Preencher com exemplos", ou saia, faça uma pré-consulta como doente e volte a entrar.',
                          'None yet. To try it: tap "Fill in with examples", or sign out, answer the pre-visit questions as a patient, and sign back in.',
                        ),
                        style: const TextStyle(color: C.muted),
                      ),
                    ),
                  for (final i in items) _IntakeTile(item: i),
                ]);
              },
            ),
          ),
        ),
      );
}

class _IntakeTile extends StatelessWidget {
  const _IntakeTile({required this.item});
  final SentIntake item;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final color = item.emergency ? C.alarm : (item.urgent ? C.urgent : C.primary);
    final t = item.sentAt;
    final time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: C.line)),
      color: C.surface,
      child: ListTile(
        leading: Icon(item.urgent ? Icons.warning_amber_rounded : Icons.description_outlined, color: color),
        title: Text(
            item.patient == null ? item.summary(lang) : '${item.patient!.name} · ${item.summary(lang)}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text([
          context.tr('Enviada às $time', 'Sent at $time'),
          if (item.urgent) item.session.assessment.redFlags.map((f) => f.label(lang)).join(' · '),
        ].join(' · ')),
        trailing: IconButton(
          tooltip: context.tr('Arquivar', 'Archive'),
          icon: const Icon(Icons.archive_outlined),
          onPressed: () => Inbox.instance.remove(item),
        ),
        onTap: () {
          Audit.instance.log('open_previsit', patientId: item.patient?.id);
          Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => ConsultScreen(session: item.session, patient: item.patient, preVisitReportId: item.reportId)));
        },
      ),
    );
  }
}

/// Who did what with patient data, and how much the AI model was used.
class AuditScreen extends StatelessWidget {
  const AuditScreen({super.key});

  static String action(String a, Lang l) => switch (a) {
        'sign_in' => l.pick('Entrou', 'Signed in'),
        'sign_out' => l.pick('Saiu', 'Signed out'),
        'pre_visit_sent' => l.pick('Pré-consulta enviada', 'Pre-visit sent'),
        'open_previsit' => l.pick('Abriu pré-consulta', 'Opened a pre-visit'),
        'open_record' => l.pick('Abriu histórico', 'Opened a record'),
        'save_report' => l.pick('Guardou relatório', 'Saved a report'),
        'print_report' => l.pick('Imprimiu relatório', 'Printed a report'),
        'export_fhir' => l.pick('Exportou FHIR', 'Exported FHIR'),
        'export_history' => l.pick('Exportou histórico', 'Exported the history'),
        'import_history' => l.pick('Importou histórico', 'Imported a history'),
        'break_glass' => l.pick('Acesso de emergência', 'Emergency access'),
        'model_call' => l.pick('Chamada ao modelo', 'Model call'),
        'model_notes' => l.pick('Notas do modelo', 'Model notes'),
        _ => a,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Registo de acessos', 'Access log')), actions: const [LangButton()]),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListenableBuilder(
              listenable: Audit.instance,
              builder: (context, _) {
                final l = context.lang;
                final events = Audit.instance.events;
                final today = DateTime.now();
                bool isToday(AuditEvent e) => e.at.year == today.year && e.at.month == today.month && e.at.day == today.day;
                final modelToday = events.where((e) => isToday(e) && (e.action == 'model_call' || e.action == 'model_notes')).toList();
                final perWho = <String, int>{};
                for (final e in modelToday) {
                  perWho[e.who] = (perWho[e.who] ?? 0) + 1;
                }
                String who(String id) => clinicianById(id)?.name(l) ?? l.pick('Doente', 'Patient');
                return ListView(padding: const EdgeInsets.all(20), children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: C.urgent.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12), border: Border.all(color: C.urgent)),
                    child: Text(
                      l.pick(
                        'Demonstração. Este registo, os médicos e as regras de acesso vivem neste browser e podem ser contornados: '
                            'mostram o desenho, não são segurança. Numa instalação real ficam num servidor, num registo só de escrita, '
                            'fora do alcance de quem o usa.',
                        'Demo. This log, the clinicians and the access rules live in this browser and can be bypassed: they show '
                            'the design, they are not security. In a real deployment they sit on a server, in an append-only log, '
                            'out of reach of the people using it.',
                      ),
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(l.pick('Uso do modelo de IA hoje', 'AI model use today'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    modelToday.isEmpty
                        ? l.pick('Nenhuma chamada hoje.', 'No calls today.')
                        : [for (final MapEntry(key: id, value: n) in perWho.entries) '${who(id)}: $n'].join(' · '),
                    style: const TextStyle(color: C.muted),
                  ),
                  const SizedBox(height: 16),
                  Text(l.pick('Acessos', 'Access'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  if (events.isEmpty) Text(l.pick('Ainda nada registado.', 'Nothing logged yet.'), style: const TextStyle(color: C.muted)),
                  for (final e in events.take(200))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SizedBox(width: 120, child: Text(formatDateTime(e.at), style: const TextStyle(fontSize: 12.5, color: C.muted))),
                        SizedBox(width: 150, child: Text(who(e.who), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                        Expanded(
                          child: Text(
                            [
                              action(e.action, l),
                              if (e.patientId != null) Records.instance.patient(e.patientId!)?.name ?? '',
                              if (e.detail.isNotEmpty) e.detail,
                            ].where((x) => x.isNotEmpty).join(' · '),
                            style: TextStyle(fontSize: 13, color: e.action == 'break_glass' ? C.alarm : C.text),
                          ),
                        ),
                      ]),
                    ),
                ]);
              },
            ),
          ),
        ),
      );
}
