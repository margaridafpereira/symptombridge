import 'package:symptom_engine/symptom_engine.dart';
import 'package:test/test.dart';

void main() {
  test('identifiers never reach the model', () {
    final out = redactIdentifiers(
      'Doente: Chamo-me Ana Maria Santos, o meu número de utente é 123456789 e o telemóvel 912 345 678. '
      'Nasci a 03/05/1990, moro no 4200-319, o email é ana.santos@mail.pt.',
    );
    for (final secret in ['Ana', 'Santos', '123456789', '912 345 678', '03/05/1990', '4200-319', 'ana.santos@mail.pt']) {
      expect(out, isNot(contains(secret)), reason: secret);
    }
    expect(out, contains('Chamo-me [name]'));
    expect(out, contains('[id]'));
    expect(out, contains('[phone]'));
  });

  test('the clinical story stays: temperature, pain, duration, age', () {
    const story = 'Doente: Tenho 34 anos, febre de 38,5 há 3 dias e a dor é 7/10. Sou a única em casa doente.';
    expect(redactIdentifiers(story), story);
    expect(redactIdentifiers("Patient: I'm 62, it's 8 out of 10, since 2 days ago."), "Patient: I'm 62, it's 8 out of 10, since 2 days ago.");
  });

  test('English names and phone numbers too', () {
    final out = redactIdentifiers('Patient: My name is John Smith, call me on +351 931 222 333.');
    expect(out, 'Patient: My name is [name], call me on [phone].');
  });
}
