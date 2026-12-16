/// What leaves the device for the language model: the clinical story, not
/// who the patient is. Identifiers are replaced before every model call;
/// the rules on the device still read the full transcript.
///
/// Kept clinical on purpose: temperatures ("38,5"), pain scores ("7/10"),
/// durations ("há 3 dias") and the age ("tenho 34 anos") stay, because the
/// model needs them and they don't identify anyone on their own.
String redactIdentifiers(String text) {
  var out = text;
  for (final (pattern, replacement) in _rules) {
    out = out.replaceAllMapped(pattern, replacement);
  }
  return out;
}

final _name = r"[A-ZÁÉÍÓÚÂÊÔÃÕÇ][\wÀ-ÿ'-]+(?:\s+(?:d[aeo]s?\s+)?[A-ZÁÉÍÓÚÂÊÔÃÕÇ][\wÀ-ÿ'-]+){0,3}";

final _rules = <(RegExp, String Function(Match))>[
  // Emails, then phone numbers (Portuguese, with or without +351), before
  // the bare nine-digit numbers so a phone isn't half-matched.
  (RegExp(r'[\w.+-]+@[\w-]+\.[\w.]+'), (_) => '[email]'),
  (RegExp(r'(?:\+351\s?)?\b[29]\d{2}[\s.]?\d{3}[\s.]?\d{3}\b'), (_) => '[phone]'),
  // Health number (número de utente), tax number (NIF), citizen card: nine digits.
  (RegExp(r'\b\d{9}\b'), (_) => '[id]'),
  // Dates, such as a date of birth.
  (RegExp(r'\b\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}\b'), (_) => '[date]'),
  // Portuguese postcodes.
  (RegExp(r'\b\d{4}-\d{3}\b'), (_) => '[postcode]'),
  // A name the patient says out loud: the lead-in, then capitalised words
  // ("sou a Ana", not "sou a única").
  (RegExp("([Cc]hamo-me|[Oo] meu nome [ée]|[Ss]ou [ao]|[Mm]y name is|I am called|I'm called)\\s+$_name"), (m) => '${m[1]} [name]'),
];
