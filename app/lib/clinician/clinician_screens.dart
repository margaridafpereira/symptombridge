import 'package:flutter/material.dart';

import '../lang.dart';
import '../records/records_screens.dart';
import '../screens/consult_screen.dart';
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
              // Anyone trying the demo gets in with one tap.
              OutlinedButton.icon(
                icon: const Icon(Icons.science_outlined, size: 18),
                label: Text(context.tr('Demonstração: entrar com o código ${ClinicianAccess.demoCode}',
                    'Demo: sign in with code ${ClinicianAccess.demoCode}')),
                onPressed: () {
                  _code.text = ClinicianAccess.demoCode;
                  _submit();
                },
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
          title: Text(context.tr('Área do profissional', 'Clinician area')),
          actions: [
            const LangButton(),
            TextButton.icon(
              icon: const Icon(Icons.logout),
              label: Text(context.tr('Sair', 'Sign out')),
              onPressed: () {
                ClinicianAccess.instance.signOut();
                Navigator.popUntil(context, (r) => r.isFirst);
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
                final items = Inbox.instance.items;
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
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => ConsultScreen(session: item.session, patient: item.patient, preVisitReportId: item.reportId))),
      ),
    );
  }
}
