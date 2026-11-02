import 'package:flutter_test/flutter_test.dart';

import 'package:ecotrace/features/home/presentation/models/alert_data.dart';

void main() {
  AlertData alert({String? code, int? eventId, String body = 'Details'}) =>
      AlertData.fromApi({
        'alert_id': 1,
        'alert_title': 'Alert',
        'alert_body': body,
        'alert_label': 'EVENT',
        'published_at': '2026-11-02T08:00:00Z',
        'notification_code': code,
        'event_id': eventId,
      });

  test('all notification codes expose their intended actionable state', () {
    expect(alert(code: 'platform_announcement', body: '').isActionable, isTrue);
    expect(alert(code: 'upcoming_event', eventId: 10).isActionable, isTrue);
    expect(alert(code: 'event_live', eventId: 10).isActionable, isTrue);
    expect(alert(code: 'event_conclusion', eventId: 10).isActionable, isTrue);
    expect(alert(code: 'event_extended', eventId: 10).isActionable, isTrue);
    expect(alert(code: 'event_update', eventId: 10).isActionable, isTrue);
    expect(alert(code: 'verification_update').isActionable, isTrue);
  });

  test('event and unknown alerts remain actionable without event context', () {
    for (final code in <String?>[
      'upcoming_event',
      'event_live',
      'event_conclusion',
      'event_extended',
      'event_update',
      'participation_confirmed',
      'legacy_code',
      null,
    ]) {
      expect(alert(code: code).isActionable, isTrue, reason: '$code');
    }
  });
}
