import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/appointment_departure_calculator.dart';
import 'package:neujimap_v2/models.dart';

Appointment _appointment({String? date, String time = '08:00'}) =>
    Appointment(
      id: '1',
      title: '약속',
      arriveDate: date,
      arriveAt: time,
      place: '장소',
      leaveInMin: 0,
      leaveAt: '00:00',
      etaAt: '00:00',
      slackMin: 0,
      progress: 0,
      recommended:
          const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
      prep: const [],
    );

void main() {
  test('calculates departure from appointment arrival and user durations', () {
    final arrivalAt = appointmentArrivalDateTime(
      _appointment(date: '2026-04-14', time: '08:00'),
    );

    expect(
      calculateRecommendedDepartureTime(
        appointmentArrivalAt: arrivalAt,
        expectedTravelMinutes: 30,
        safetyBufferMinutes: 5,
      ),
      DateTime(2026, 4, 14, 7, 25),
    );
  });

  test('returns no calculation when appointment input is missing or invalid', () {
    expect(appointmentArrivalDateTime(_appointment()), isNull);
    expect(
      appointmentArrivalDateTime(
        _appointment(date: '2026-02-30', time: '08:00'),
      ),
      isNull,
    );
    expect(
      appointmentArrivalDateTime(
        _appointment(date: '2026-04-14', time: '24:00'),
      ),
      isNull,
    );
    expect(
      calculateRecommendedDepartureTime(
        appointmentArrivalAt: DateTime(2026, 4, 14, 8),
        expectedTravelMinutes: null,
        safetyBufferMinutes: 5,
      ),
      isNull,
    );
  });
}
