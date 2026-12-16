import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:symptom_engine/symptom_engine.dart';

import '../records/records.dart';
import '../records/audit.dart';
import '../records/storage.dart';
import '../session.dart';
import 'team.dart';

export 'team.dart';

/// Who is signed in, and which patients they may see. A real deployment
/// would use the institution's sign-in (SSO, professional card) and enforce
/// access on the server; this demo uses made-up clinicians and a code shown
/// on the sign-in page, and enforces the rule in the browser only.
class ClinicianAccess extends ChangeNotifier {
  ClinicianAccess._();
  static final instance = ClinicianAccess._();

  static const demoCode = '2468';

  Clinician? _current;
  Clinician? get current => _current;
  bool get signedIn => _current != null;

  /// Emergency access to every patient, with the reason given. Logged, and
  /// gone at sign-out.
  String? _breakGlass;
  bool get breakGlass => _breakGlass != null;

  /// The code signs in as the family doctor.
  bool signIn(String code) {
    if (code.trim() != demoCode) {
      _current = null;
      notifyListeners();
      return false;
    }
    signInAs(familyDoctor);
    return true;
  }

  void signInAs(Clinician c) {
    _current = c;
    _breakGlass = null;
    Audit.instance.actor = c.id;
    Audit.instance.log('sign_in');
    notifyListeners();
  }

  void signOut() {
    if (_current != null) Audit.instance.log('sign_out');
    _current = null;
    _breakGlass = null;
    Audit.instance.actor = 'patient';
    notifyListeners();
  }

  void startBreakGlass(String reason) {
    _breakGlass = reason;
    Audit.instance.log('break_glass', detail: reason);
    notifyListeners();
  }

  /// The patient's care team, or anyone during emergency access. Records
  /// from before care teams existed have none and stay visible.
  bool canSee(Patient? p) {
    if (!signedIn) return false;
    if (p == null || breakGlass || p.careTeam.isEmpty) return true;
    return p.careTeam.contains(_current!.id);
  }
}

/// A pre-visit interview the patient sent.
class SentIntake {
  SentIntake(this.session, this.sentAt, {this.patient, this.reportId});
  final Session session;
  final DateTime sentAt;

  /// Who sent it, and the pre-visit report saved in their history.
  final Patient? patient;
  final String? reportId;

  bool get emergency => session.assessment.redFlags.any((f) => f.urgency == Urgency.emergency);
  bool get urgent => session.assessment.redFlags.isNotEmpty;

  /// The first complaints the patient mentioned, for the list.
  String summary(Lang lang) {
    final present = session.assessment.extraction.present.toList();
    return present.isEmpty
        ? lang.pick('Sem sintomas identificados', 'No symptoms found')
        : present.take(3).map((f) => f.concept.label(lang)).join(', ');
  }
}

/// Pre-visit interviews waiting for the clinician, kept in this browser so a
/// reload doesn't lose them. Across devices it would be a small sync service.
class Inbox extends ChangeNotifier {
  Inbox._();
  static final instance = Inbox._();

  static const _key = 'symptombridge.inbox.v1';

  final _items = <SentIntake>[];
  bool _loaded = false;

  /// Each one is read again with the rules; the model joins when the
  /// clinician opens it.
  void _load() {
    if (_loaded) return;
    _loaded = true;
    final raw = readStore(_key);
    if (raw == null) return;
    try {
      for (final j in jsonDecode(raw) as List) {
        final m = j as Map<String, dynamic>;
        final session = Session(lang: Lang.values.byName(m['lang'] as String), rulesOnly: true)..load(m['transcript'] as String);
        final patientId = m['patientId'] as String?;
        _items.add(SentIntake(session, DateTime.parse(m['sentAt'] as String),
            patient: patientId == null ? null : Records.instance.patient(patientId), reportId: m['reportId'] as String?));
      }
    } catch (_) {
      // Written by an incompatible version: start with an empty inbox.
      _items.clear();
    }
  }

  void _save() {
    writeStore(_key, jsonEncode([
      for (final i in _items)
        {
          'lang': i.session.lang.name,
          'transcript': i.session.transcript,
          'sentAt': i.sentAt.toIso8601String(),
          if (i.patient != null) 'patientId': i.patient!.id,
          if (i.reportId != null) 'reportId': i.reportId,
        },
    ]));
    notifyListeners();
  }

  /// Emergencies first, then urgent, then the oldest.
  List<SentIntake> get items {
    _load();
    return [..._items]..sort((a, b) {
        int rank(SentIntake i) => i.emergency ? 0 : (i.urgent ? 1 : 2);
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : a.sentAt.compareTo(b.sentAt);
      });
  }

  void add(SentIntake i) {
    _load();
    _items.add(i);
    _save();
  }

  @visibleForTesting
  void clear() {
    _items.clear();
    _loaded = true;
  }

  /// As after a page reload: forget what is in memory, read the store again.
  @visibleForTesting
  void reloadForTest() {
    _items.clear();
    _loaded = false;
  }

  /// Archives it: it leaves the inbox; the pre-visit stays in the patient's history.
  /// Drops the pre-visits that match (the demo switching language).
  void removeWhere(bool Function(SentIntake i) test) {
    _load();
    final gone = _items.where(test).toList();
    if (gone.isEmpty) return;
    for (final i in gone) {
      _items.remove(i);
      i.session.dispose();
    }
    _save();
  }

  void remove(SentIntake i) {
    _load();
    _items.remove(i);
    i.session.dispose();
    _save();
  }
}
