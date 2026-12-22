import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/departure_alarm_service.dart';

void main() {
  test('converts Seoul wall-clock values to the correct notification instant',
      () {
    final notificationTime =
        seoulNotificationTime(DateTime.utc(2026, 12, 23, 23, 50));

    expect(notificationTime.location.name, 'Asia/Seoul');
    expect(notificationTime.hour, 23);
    expect(notificationTime.minute, 50);
    expect(notificationTime.toUtc(), DateTime.utc(2026, 12, 23, 14, 50));
  });

  test('converts after-midnight Seoul times without shifting the service date',
      () {
    final notificationTime =
        seoulNotificationTime(DateTime.utc(2026, 12, 24, 0, 20));

    expect(notificationTime.year, 2026);
    expect(notificationTime.month, 12);
    expect(notificationTime.day, 24);
    expect(notificationTime.toUtc(), DateTime.utc(2026, 12, 23, 15, 20));
  });

  test('rejects a recommended departure time that is not in the future', () {
    expect(
      () => validateDepartureAlarmTime(
        DateTime.utc(2026, 12, 23, 23, 50),
        now: DateTime.utc(2026, 12, 23, 14, 50),
      ),
      throwsA(isA<DepartureAlarmException>()),
    );
  });

  test('reports unsupported platforms rather than simulating an alarm',
      () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final service = AndroidLocalDepartureAlarmService();
    await expectLater(
      service.scheduleDeparture(
        recommendedLeaveAt: DateTime.utc(2026, 12, 24, 1),
        originStation: '신촌',
        destinationStation: '건대입구',
      ),
      throwsA(isA<DepartureAlarmException>()),
    );
  });
}
