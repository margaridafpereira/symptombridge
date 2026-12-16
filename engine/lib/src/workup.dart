import 'dart:convert';

import 'package:http/http.dart' as http;

import 'differential.dart';
import 'lang.dart';
import 'privacy.dart';

/// What a clinician usually orders and, for conditions that aren't
/// dangerous, the usual first-line treatment. General guidance written into
/// the knowledge base, not advice for a particular patient: it never shows a
/// dose, and the clinician checks allergies, interactions, pregnancy and
/// kidney function against local guidelines.
class Workup {
  const Workup({required this.testsPt, required this.testsEn, this.treatmentPt = const [], this.treatmentEn = const []});
  final List<String> testsPt, testsEn, treatmentPt, treatmentEn;

  List<String> tests(Lang l) => l == Lang.pt ? testsPt : testsEn;

  /// Tests in order of value: what to order first, then what only some
  /// patients need ("if…", "only if…", "usually none"), as a clinician would
  /// sequence them. The split reads the wording, so a test written as a
  /// condition is never presented as routine.
  List<String> first(Lang l) => [for (final t in tests(l)) if (!_conditional(t, l)) t];
  List<String> ifNeeded(Lang l) => [for (final t in tests(l)) if (_conditional(t, l)) t];

  /// Empty for a condition that must not be missed: that one is treated
  /// once confirmed, not from a list.
  List<String> treatment(Lang l) => l == Lang.pt ? treatmentPt : treatmentEn;
}

final _conditionalPt = RegExp(r'(^|\s)(se|só)\s|em regra|nenhum|sem (imagem|análises)|por rotina', caseSensitive: false);
final _conditionalEn = RegExp(r'\b(if|only)\b|usually|^none\b|no routine', caseSensitive: false);

bool _conditional(String test, Lang l) => (l == Lang.pt ? _conditionalPt : _conditionalEn).hasMatch(test);

Workup? workupFor(Condition c) => _workups[c.id];

const _workups = <String, Workup>{
  // Chest
  'acs': Workup(
    testsPt: ['ECG de 12 derivações nos primeiros 10 minutos', 'Troponina de alta sensibilidade, seriada', 'Radiografia do tórax', 'Hemograma, ionograma, função renal e glicemia'],
    testsEn: ['12-lead ECG within 10 minutes', 'High-sensitivity troponin, serial', 'Chest X-ray', 'Blood count, electrolytes, kidney function and glucose'],
  ),
  'pe': Workup(
    testsPt: ['Probabilidade clínica (Wells)', 'D-dímeros se a probabilidade for baixa', 'Angio-TC pulmonar', 'ECG e gasometria arterial'],
    testsEn: ['Clinical probability (Wells)', 'D-dimer if probability is low', 'CT pulmonary angiogram', 'ECG and arterial blood gas'],
  ),
  'pericarditis': Workup(
    testsPt: ['ECG (supra-ST difuso, infra-PR)', 'Ecocardiograma', 'PCR e troponina'],
    testsEn: ['ECG (diffuse ST elevation, PR depression)', 'Echocardiogram', 'CRP and troponin'],
    treatmentPt: ['AINE (ex.: ibuprofeno) com proteção gástrica', 'Colchicina associada', 'Evitar esforço até resolver'],
    treatmentEn: ['NSAID (e.g. ibuprofen) with gastric protection', 'Add colchicine', 'Avoid strenuous exercise until resolved'],
  ),
  'msk_chest': Workup(
    testsPt: ['ECG se houver qualquer dúvida de causa cardíaca'],
    testsEn: ['ECG if a cardiac cause is in any doubt'],
    treatmentPt: ['Paracetamol ou AINE por poucos dias', 'Calor local', 'Explicar que é benigno e quando voltar'],
    treatmentEn: ['Paracetamol or an NSAID for a few days', 'Local heat', 'Explain it is benign and when to come back'],
  ),
  'gord': Workup(
    testsPt: ['Em regra nenhum', 'Endoscopia se disfagia, perda de peso, anemia ou início acima dos 55 anos'],
    testsEn: ['Usually none', 'Endoscopy if dysphagia, weight loss, anaemia or onset over 55'],
    treatmentPt: ['Inibidor da bomba de protões durante 4 a 8 semanas', 'Antiácido em SOS', 'Refeições ligeiras, elevar a cabeceira, evitar álcool e tabaco'],
    treatmentEn: ['Proton pump inhibitor for 4 to 8 weeks', 'Antacid as needed', 'Smaller meals, raise the head of the bed, avoid alcohol and smoking'],
  ),
  'panic': Workup(
    testsPt: ['ECG, glicemia e TSH para excluir causa orgânica'],
    testsEn: ['ECG, glucose and TSH to rule out a physical cause'],
    treatmentPt: ['Explicar o que aconteceu e técnicas de respiração', 'Psicoterapia (terapia cognitivo-comportamental)', 'Se recorrente: considerar ISRS e referenciar'],
    treatmentEn: ['Explain what happened; breathing techniques', 'Psychotherapy (CBT)', 'If recurrent: consider an SSRI and refer'],
  ),

  // Head
  'migraine': Workup(
    testsPt: ['Nenhum se o exame neurológico for normal', 'Imagem só com sinais de alarme'],
    testsEn: ['None if the neurological examination is normal', 'Imaging only with red flags'],
    treatmentPt: ['AINE (ex.: ibuprofeno) ou paracetamol logo no início da crise', 'Triptano se não responder', 'Antiemético se houver náuseas', 'Evitar analgésicos mais de 10 dias por mês'],
    treatmentEn: ['NSAID (e.g. ibuprofen) or paracetamol early in the attack', 'A triptan if that fails', 'An antiemetic for nausea', 'Avoid painkillers on more than 10 days a month'],
  ),
  'tension': Workup(
    testsPt: ['Nenhum se o exame neurológico for normal'],
    testsEn: ['None if the neurological examination is normal'],
    treatmentPt: ['Paracetamol ou ibuprofeno', 'Evitar analgésicos mais de 10 a 15 dias por mês', 'Sono, pausas e postura'],
    treatmentEn: ['Paracetamol or ibuprofen', 'Avoid painkillers on more than 10 to 15 days a month', 'Sleep, breaks and posture'],
  ),
  'sah': Workup(
    testsPt: ['TC crânio-encefálica sem contraste, urgente', 'Punção lombar se a TC for normal', 'Angio-TC'],
    testsEn: ['Urgent non-contrast head CT', 'Lumbar puncture if the CT is normal', 'CT angiogram'],
  ),
  'meningitis': Workup(
    testsPt: ['Hemoculturas', 'Punção lombar (TC antes, se indicado)', 'Hemograma e PCR', 'Antibiótico empírico sem esperar pelos exames'],
    testsEn: ['Blood cultures', 'Lumbar puncture (CT first if indicated)', 'Blood count and CRP', 'Empirical antibiotics without waiting for results'],
  ),
  'sinusitis': Workup(
    testsPt: ['Diagnóstico clínico; sem imagem por rotina'],
    testsEn: ['Clinical diagnosis; no routine imaging'],
    treatmentPt: ['Soro fisiológico nasal', 'Paracetamol ou ibuprofeno', 'Corticoide nasal se mais de 10 dias', 'Antibiótico só se mais de 10 dias sem melhorar ou se piorar depois de melhorar'],
    treatmentEn: ['Saline nasal rinse', 'Paracetamol or ibuprofen', 'Nasal steroid if over 10 days', 'Antibiotic only if over 10 days without improvement or worse after improving'],
  ),
  'stroke': Workup(
    testsPt: ['Glicemia capilar imediata', 'TC ou angio-TC crânio-encefálica urgente (Via Verde AVC)', 'ECG', 'Hemograma e coagulação'],
    testsEn: ['Capillary glucose now', 'Urgent head CT or CT angiogram (stroke pathway)', 'ECG', 'Blood count and clotting'],
  ),

  // Abdomen
  'appendicitis': Workup(
    testsPt: ['Hemograma e PCR', 'Teste de gravidez (β-hCG) em mulheres em idade fértil', 'Urina II', 'Ecografia abdominal (ou TC)', 'Avaliação por cirurgia'],
    testsEn: ['Blood count and CRP', 'Pregnancy test (β-hCG) in women of childbearing age', 'Urinalysis', 'Abdominal ultrasound (or CT)', 'Surgical review'],
  ),
  'biliary': Workup(
    testsPt: ['Ecografia abdominal', 'Hemograma e PCR', 'Função hepática e bilirrubina', 'Amilase ou lipase'],
    testsEn: ['Abdominal ultrasound', 'Blood count and CRP', 'Liver function and bilirubin', 'Amylase or lipase'],
    treatmentPt: ['Analgesia com AINE ou paracetamol', 'Dieta pobre em gordura', 'Referenciar a cirurgia', 'Urgência se febre ou icterícia'],
    treatmentEn: ['NSAID or paracetamol for pain', 'Low-fat diet', 'Refer to surgery', 'Emergency if fever or jaundice'],
  ),
  'gastroenteritis': Workup(
    testsPt: ['Em regra nenhum', 'Ionograma e função renal se desidratado', 'Coprocultura se sangue, febre alta, mais de 7 dias ou imunodeprimido'],
    testsEn: ['Usually none', 'Electrolytes and kidney function if dehydrated', 'Stool culture if blood, high fever, over 7 days or immunosuppressed'],
    treatmentPt: ['Solução de reidratação oral', 'Paracetamol para a febre', 'Antiemético se os vómitos impedirem beber', 'Evitar antidiarreicos se houver sangue ou febre'],
    treatmentEn: ['Oral rehydration solution', 'Paracetamol for fever', 'An antiemetic if vomiting stops them drinking', 'Avoid antidiarrhoeals with blood or fever'],
  ),
  'renal_colic': Workup(
    testsPt: ['Urina II (hematúria)', 'Função renal', 'Ecografia renal ou TC sem contraste', 'Teste de gravidez em mulheres em idade fértil'],
    testsEn: ['Urinalysis (blood)', 'Kidney function', 'Renal ultrasound or non-contrast CT', 'Pregnancy test in women of childbearing age'],
    treatmentPt: ['AINE como primeira linha', 'Paracetamol ou opioide se o AINE estiver contraindicado', 'Alfa-bloqueante para cálculos distais', 'Urgência se febre ou rim único'],
    treatmentEn: ['NSAID first line', 'Paracetamol or an opioid if NSAIDs are contraindicated', 'Alpha-blocker for distal stones', 'Emergency if fever or a single kidney'],
  ),
  'uti': Workup(
    testsPt: ['Tira-teste de urina', 'Urocultura se homem, grávida, recorrente ou sem resposta'],
    testsEn: ['Urine dipstick', 'Urine culture if male, pregnant, recurrent or not responding'],
    treatmentPt: ['Cistite não complicada na mulher: fosfomicina ou nitrofurantoína, segundo a norma local', 'Hidratação e paracetamol', 'Febre ou dor lombar: pensar em pielonefrite'],
    treatmentEn: ['Uncomplicated cystitis in women: fosfomycin or nitrofurantoin, per local guidance', 'Fluids and paracetamol', 'Fever or flank pain: think pyelonephritis'],
  ),
  'ectopic': Workup(
    testsPt: ['β-hCG', 'Ecografia transvaginal', 'Hemograma, grupo sanguíneo e Rh'],
    testsEn: ['β-hCG', 'Transvaginal ultrasound', 'Blood count, blood group and Rh'],
  ),
  'gi_bleed': Workup(
    testsPt: ['Hemograma, coagulação e ureia', 'Grupo sanguíneo e prova cruzada', 'Endoscopia digestiva alta urgente'],
    testsEn: ['Blood count, clotting and urea', 'Group and crossmatch', 'Urgent upper GI endoscopy'],
  ),

  // Breathing
  'asthma': Workup(
    testsPt: ['Débito expiratório máximo (PEF)', 'Saturação de O₂', 'Gasometria se grave'],
    testsEn: ['Peak expiratory flow', 'Oxygen saturation', 'Blood gas if severe'],
    treatmentPt: ['Salbutamol inalado com câmara expansora', 'Corticoide oral durante 5 dias', 'Rever a técnica inalatória e o plano de ação', 'Urgência se SpO₂ abaixo de 92% ou não conseguir falar'],
    treatmentEn: ['Inhaled salbutamol with a spacer', 'Oral steroid for 5 days', 'Check inhaler technique and the action plan', 'Emergency if SpO₂ below 92% or unable to talk'],
  ),
  'copd': Workup(
    testsPt: ['Saturação de O₂ e gasometria', 'Radiografia do tórax', 'Hemograma e PCR', 'ECG'],
    testsEn: ['Oxygen saturation and blood gas', 'Chest X-ray', 'Blood count and CRP', 'ECG'],
    treatmentPt: ['Aumentar o broncodilatador de curta ação', 'Corticoide oral durante 5 dias', 'Antibiótico se a expetoração for purulenta'],
    treatmentEn: ['Step up the short-acting bronchodilator', 'Oral steroid for 5 days', 'Antibiotic if the sputum is purulent'],
  ),
  'pneumonia': Workup(
    testsPt: ['Radiografia do tórax', 'Saturação de O₂', 'Hemograma, PCR e ureia (CURB-65)'],
    testsEn: ['Chest X-ray', 'Oxygen saturation', 'Blood count, CRP and urea (CURB-65)'],
    treatmentPt: ['CURB-65 de 0 a 1: tratamento em casa', 'Amoxicilina; macrólido ou doxiciclina se alergia', 'Reavaliar em 48 a 72 horas'],
    treatmentEn: ['CURB-65 of 0 to 1: treat at home', 'Amoxicillin; a macrolide or doxycycline if allergic', 'Review in 48 to 72 hours'],
  ),
  'heart_failure': Workup(
    testsPt: ['NT-proBNP', 'ECG', 'Ecocardiograma', 'Radiografia do tórax', 'Função renal e ionograma'],
    testsEn: ['NT-proBNP', 'ECG', 'Echocardiogram', 'Chest X-ray', 'Kidney function and electrolytes'],
    treatmentPt: ['Diurético de ansa se houver congestão', 'Otimizar a terapêutica de fundo com a cardiologia', 'Pesar-se todos os dias'],
    treatmentEn: ['Loop diuretic if congested', 'Optimise long-term treatment with cardiology', 'Daily weights'],
  ),
  'urti': Workup(
    testsPt: ['Nenhum'],
    testsEn: ['None'],
    treatmentPt: ['Paracetamol ou ibuprofeno para a febre e a dor', 'Hidratação e repouso', 'Soro fisiológico nasal', 'Sem antibiótico'],
    treatmentEn: ['Paracetamol or ibuprofen for fever and pain', 'Fluids and rest', 'Saline nasal rinse', 'No antibiotics'],
  ),
  'flu': Workup(
    testsPt: ['Teste para influenza se grupo de risco ou internamento'],
    testsEn: ['Influenza test if high risk or admitted'],
    treatmentPt: ['Paracetamol, hidratação e repouso', 'Oseltamivir nas primeiras 48 horas se grupo de risco'],
    treatmentEn: ['Paracetamol, fluids and rest', 'Oseltamivir within 48 hours if high risk'],
  ),
  // Musculoskeletal: the treatment lines say when physiotherapy fits; a red
  // flag removes them on the clinician's panel.
  'mechanical_back': Workup(
    testsPt: ['Sem imagem nem análises por rotina', 'Rever os sinais de alarme (cauda equina, infeção, tumor, fratura)'],
    testsEn: ['No routine imaging or blood tests', 'Check the red flags (cauda equina, infection, tumour, fracture)'],
    treatmentPt: ['Manter-se ativo; evitar repouso na cama', 'Exercício e fisioterapia orientados (incluindo fisioterapia digital)', 'AINE por pouco tempo se necessário', 'Explicar a evolução habitualmente favorável'],
    treatmentEn: ['Stay active; avoid bed rest', 'Guided exercise and physiotherapy (digital physiotherapy included)', 'Short course of an NSAID if needed', 'Explain the usually good outlook'],
  ),
  'sciatica': Workup(
    testsPt: ['Exame neurológico dos membros inferiores', 'RM só se défice progressivo ou mais de 6 semanas sem melhorar'],
    testsEn: ['Neurological examination of the legs', 'MRI only if a progressive deficit or over 6 weeks without improvement'],
    treatmentPt: ['Manter-se ativo', 'Exercício e fisioterapia orientados (incluindo fisioterapia digital)', 'Analgesia (AINE ou paracetamol)', 'Referenciar se fraqueza que agrava'],
    treatmentEn: ['Stay active', 'Guided exercise and physiotherapy (digital physiotherapy included)', 'Pain relief (NSAID or paracetamol)', 'Refer if weakness is getting worse'],
  ),
  'cauda_equina': Workup(
    testsPt: ['RM lombar urgente', 'Sensibilidade perineal e tónus anal', 'Volume residual pós-miccional'],
    testsEn: ['Urgent lumbar MRI', 'Perineal sensation and anal tone', 'Post-void residual volume'],
  ),
  'spinal_serious': Workup(
    testsPt: ['Hemograma, PCR e VS', 'RM da coluna', 'Hemoculturas se febre'],
    testsEn: ['Blood count, CRP and ESR', 'Spinal MRI', 'Blood cultures if febrile'],
  ),
  'neck_mechanical': Workup(
    testsPt: ['Sem imagem por rotina', 'Exame neurológico dos membros superiores'],
    testsEn: ['No routine imaging', 'Neurological examination of the arms'],
    treatmentPt: ['Manter o movimento', 'Exercício e fisioterapia orientados (incluindo fisioterapia digital)', 'Paracetamol ou AINE por pouco tempo', 'Postura e pausas no trabalho'],
    treatmentEn: ['Keep moving', 'Guided exercise and physiotherapy (digital physiotherapy included)', 'Paracetamol or an NSAID for a short time', 'Posture and breaks at work'],
  ),
  'knee_oa': Workup(
    testsPt: ['Diagnóstico clínico acima dos 45 anos', 'Radiografia só se dúvida ou antes de referenciar'],
    testsEn: ['Clinical diagnosis over 45', 'X-ray only if in doubt or before referral'],
    treatmentPt: ['Exercício e fisioterapia orientados (incluindo fisioterapia digital): reforço muscular', 'Perder peso se excesso', 'AINE tópico; paracetamol', 'Referenciar a ortopedia se não melhorar'],
    treatmentEn: ['Guided exercise and physiotherapy (digital physiotherapy included): strengthening', 'Lose weight if overweight', 'Topical NSAID; paracetamol', 'Refer to orthopaedics if not improving'],
  ),
  'knee_injury': Workup(
    testsPt: ['Regras de Ottawa para decidir a radiografia', 'RM se bloqueio verdadeiro ou instabilidade'],
    testsEn: ['Ottawa knee rules to decide on an X-ray', 'MRI if true locking or instability'],
    treatmentPt: ['Gelo, elevação e carga conforme tolerado', 'Exercício e fisioterapia orientados (incluindo fisioterapia digital)', 'Ortopedia se bloqueio ou instabilidade'],
    treatmentEn: ['Ice, elevation and weight-bearing as tolerated', 'Guided exercise and physiotherapy (digital physiotherapy included)', 'Orthopaedics if locking or instability'],
  ),
  'rotator_cuff': Workup(
    testsPt: ['Exame do ombro (arco doloroso, força)', 'Ecografia se fraqueza ou sem melhoria em 6 semanas'],
    testsEn: ['Shoulder examination (painful arc, strength)', 'Ultrasound if weak or no better in 6 weeks'],
    treatmentPt: ['Exercício e fisioterapia orientados (incluindo fisioterapia digital)', 'AINE ou paracetamol', 'Infiltração com corticoide se não melhorar', 'Excluir dor referida do coração se esforço ou suores'],
    treatmentEn: ['Guided exercise and physiotherapy (digital physiotherapy included)', 'NSAID or paracetamol', 'Steroid injection if not improving', 'Rule out cardiac pain if exertional or sweaty'],
  ),
  'septic_arthritis': Workup(
    testsPt: ['Punção articular (Gram, cultura, cristais) antes do antibiótico', 'Hemograma, PCR e hemoculturas'],
    testsEn: ['Joint aspiration (Gram, culture, crystals) before antibiotics', 'Blood count, CRP and blood cultures'],
  ),
  'anaphylaxis': Workup(
    testsPt: ['Triptase sérica 1 a 2 horas após o início', 'Monitorização: SpO₂, tensão arterial, ECG'],
    testsEn: ['Serum tryptase 1 to 2 hours after onset', 'Monitoring: SpO₂, blood pressure, ECG'],
  ),
};

/// A note the language model adds for this particular patient. Shown apart
/// from [Workup] and marked as the model's, never merged into it.
class ModelNote {
  const ModelNote(this.kind, this.text);

  /// "test", "treatment" or "caution".
  final String kind;
  final String text;
}

/// Asks the Worker for notes on this case. Only on request: it spends one
/// model call.
Future<List<ModelNote>> askWorkupNotes(
  Uri worker, {
  required Lang lang,
  required String transcript,
  required List<String> hypotheses,
  required List<String> redFlags,
  required bool emergency,
  http.Client? client,
}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .post(worker.resolve('workup'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'lang': lang.name,
              'transcript': redactIdentifiers(transcript),
              'hypotheses': hypotheses,
              'redFlags': redFlags,
              'emergency': emergency,
            }))
        .timeout(const Duration(seconds: 40));
    final json = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) throw Exception(json['error'] ?? 'HTTP ${r.statusCode}');
    return [
      for (final n in (json['notes'] as List? ?? const []))
        if (n is Map && n['text'] is String && const {'test', 'treatment', 'caution'}.contains(n['kind']))
          // The Worker already drops treatment in an emergency; drop it here too.
          if (!(emergency && n['kind'] == 'treatment')) ModelNote(n['kind'] as String, (n['text'] as String).trim()),
    ];
  } finally {
    if (client == null) c.close();
  }
}
