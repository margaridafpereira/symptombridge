import 'package:symptom_engine/symptom_engine.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime(2026, 12, 15);
  Visit v(int monthsAgo, Set<String> present) => Visit(DateTime(now.year, now.month - monthsAgo, 10), present);

  test('complaints across body systems over months raise the pattern', () {
    final alert = longitudinalPattern([
      v(13, {'fatigue', 'myalgia'}),
      v(9, {'headache', 'dizziness'}),
      v(5, {'rash', 'knee_pain'}),
      v(0, {'confusion', 'headache', 'fatigue'}),
    ], now: now);
    expect(alert, isNotNull);
    expect(alert!.visits, 4);
    expect(alert.months, 13);
    expect(alert.systems, containsAll([BodySystem.general, BodySystem.neurological, BodySystem.skin, BodySystem.musculoskeletal]));
    expect(alert.text(Lang.pt), contains('doença autoimune'));
  });

  test('the same complaint in three visits raises it, even in one system', () {
    final alert = longitudinalPattern([v(6, {'headache'}), v(3, {'headache'}), v(1, {'headache'})], now: now);
    expect(alert?.recurring.single.id, 'headache');
    expect(alert!.text(Lang.en), contains('underlying cause'));
  });

  test('no pattern: too few visits, one system, or visits older than the window', () {
    expect(longitudinalPattern([v(2, {'headache', 'rash', 'cough'}), v(1, {'fever'})], now: now), isNull, reason: 'two visits');
    expect(longitudinalPattern([v(6, {'cough'}), v(3, {'sore_throat'}), v(1, {'runny_nose'})], now: now), isNull,
        reason: 'three colds: one system, nothing repeated three times');
    expect(longitudinalPattern([v(40, {'headache'}), v(30, {'headache'}), v(1, {'headache'})], now: now), isNull,
        reason: 'only one visit in the last 18 months');
  });

  test('three systems in only three visits is ordinary life, not a pattern', () {
    expect(longitudinalPattern([v(9, {'cough'}), v(5, {'low_back_pain'}), v(1, {'dysuria'})], now: now), isNull);
  });

  test('modifiers and history do not count as complaints', () {
    expect(longitudinalPattern([v(6, {'cancer_history'}), v(3, {'cancer_history'}), v(1, {'cancer_history'})], now: now), isNull);
  });
}
