import 'package:symptom_engine/symptom_engine.dart';

/// A clinician of the demo. In a real deployment these come from the
/// institution's directory and sign-in; here they are made up and fixed.
class Clinician {
  const Clinician(this.id, this.namePt, this.nameEn, this.rolePt, this.roleEn);
  final String id;
  final String namePt, nameEn, rolePt, roleEn;

  String name(Lang l) => l.pick(namePt, nameEn);
  String role(Lang l) => l.pick(rolePt, roleEn);
}

const familyDoctor = Clinician('ana', 'Dra. Ana Costa', 'Dr Ana Costa', 'Medicina Geral e Familiar', 'General practice');
const rheumatologist = Clinician('rui', 'Dr. Rui Lopes', 'Dr Rui Lopes', 'Reumatologia', 'Rheumatology');

const demoClinicians = [familyDoctor, rheumatologist];

Clinician? clinicianById(String? id) => demoClinicians.where((c) => c.id == id).firstOrNull;
