import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'storage.dart';

/// One thing someone did with patient data: who, when, what, which patient.
class AuditEvent {
  const AuditEvent(this.at, this.who, this.action, {this.patientId, this.detail = ''});
  final DateTime at;

  /// A clinician id, or "patient" for what the patient sends.
  final String who;
  final String action;
  final String? patientId;
  final String detail;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'who': who,
        'action': action,
        if (patientId != null) 'patient': patientId,
        if (detail.isNotEmpty) 'detail': detail,
      };

  factory AuditEvent.fromJson(Map<String, dynamic> j) => AuditEvent(DateTime.parse(j['at'] as String), j['who'] as String, j['action'] as String,
      patientId: j['patient'] as String?, detail: j['detail'] as String? ?? '');
}

/// What was done, by whom: every record opened, report saved or exported,
/// emergency access, and every call to the language model with its size, so
/// use can be traced per clinician.
///
/// A demo: the log lives in this browser and anyone can clear it. A real one
/// is append-only, server-side and outside the clinicians' reach.
class Audit extends ChangeNotifier {
  Audit._();
  static final instance = Audit._();

  static const _key = 'symptombridge.audit.v1';
  static const _keep = 500;

  /// Who is acting now; the clinician sign-in sets it.
  String actor = 'patient';

  final _events = <AuditEvent>[];
  bool _loaded = false;

  void _load() {
    if (_loaded) return;
    _loaded = true;
    final raw = readStore(_key);
    if (raw == null) return;
    try {
      _events.addAll([for (final e in jsonDecode(raw) as List) AuditEvent.fromJson(e as Map<String, dynamic>)]);
    } catch (_) {
      _events.clear();
    }
  }

  /// Newest first.
  List<AuditEvent> get events {
    _load();
    return _events.reversed.toList();
  }

  void log(String action, {String? patientId, String detail = ''}) {
    _load();
    _events.add(AuditEvent(DateTime.now(), actor, action, patientId: patientId, detail: detail));
    if (_events.length > _keep) _events.removeRange(0, _events.length - _keep);
    writeStore(_key, jsonEncode([for (final e in _events) e.toJson()]));
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _events.clear();
    _loaded = true;
    actor = 'patient';
  }
}
