import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/appointment_line2_departure_calculator.dart';
import 'package:neujimap_v2/data/line2_timetable_parser.dart';

void main() {
  final serviceDayStart = DateTime.utc(2026, 12, 23);

  test('finds the latest direct train in the correct direction', () {
    final result = calculateAppointmentLine2Departure(
      timetable: [
        ..._run(
          trainNumber: '1001',
          direction: 'IN',
          originDeparture: '10:00:00',
          destinationArrival: '10:20:00',
        ),
        ..._run(
          trainNumber: '1002',
          direction: 'IN',
          originDeparture: '10:15:00',
          destinationArrival: '10:35:00',
        ),
      ],
      originStation: '출발역',
      destinationStation: '도착역',
      weekTag: 'DAY',
      serviceDayStart: serviceDayStart,
      appointmentArrivalAt: DateTime.utc(2026, 12, 23, 11),
    );

    expect(result, isNotNull);
    expect(result!.originRecord.trainNumber, '1002');
    expect(result.trainDepartureAt, DateTime.utc(2026, 12, 23, 10, 15));
    expect(result.destinationArrivalAt, DateTime.utc(2026, 12, 23, 10, 35));
  });

  test('uses the reverse-direction run only for its actual station order', () {
    final timetable = [
      ..._run(
        trainNumber: '2001',
        direction: 'IN',
        originDeparture: '08:00:00',
        destinationArrival: '08:20:00',
      ),
      ..._run(
        trainNumber: '2002',
        direction: 'OUT',
        origin: '도착역',
        destination: '출발역',
        originDeparture: '08:05:00',
        destinationArrival: '08:25:00',
      ),
    ];

    final forward = calculateAppointmentLine2Departure(
      timetable: timetable,
      originStation: '출발역',
      destinationStation: '도착역',
      weekTag: 'DAY',
      serviceDayStart: serviceDayStart,
      appointmentArrivalAt: DateTime.utc(2026, 12, 23, 9),
    );
    final reverse = calculateAppointmentLine2Departure(
      timetable: timetable,
      originStation: '도착역',
      destinationStation: '출발역',
      weekTag: 'DAY',
      serviceDayStart: serviceDayStart,
      appointmentArrivalAt: DateTime.utc(2026, 12, 23, 9),
    );

    expect(forward?.originRecord.trainNumber, '2001');
    expect(reverse?.originRecord.trainNumber, '2002');
  });

  test('returns unavailable for branches, unmatched runs, and unsupported tags',
      () {
    final branchRun = _run(
      trainNumber: '3001',
      direction: 'DOWN',
      originDeparture: '10:00:00',
      destinationArrival: '10:20:00',
    );

    AppointmentLine2DepartureRecommendation? calculate(
      List<Line2TimetableRecord> records, {
      String tag = 'DAY',
    }) =>
        calculateAppointmentLine2Departure(
          timetable: records,
          originStation: '출발역',
          destinationStation: '도착역',
          weekTag: tag,
          serviceDayStart: serviceDayStart,
          appointmentArrivalAt: DateTime.utc(2026, 12, 23, 11),
        );

    expect(calculate(branchRun), isNull);
    final mismatchedBranchRun = [
      _record(
        rowNumber: 3,
        stationName: '출발역',
        direction: 'IN',
        trainNumber: '3002',
        departureTime: '10:00:00',
        branchCode: '0',
        startStationName: '출발역',
        destinationStationName: '도착역',
      ),
      _record(
        rowNumber: 4,
        stationName: '도착역',
        direction: 'IN',
        trainNumber: '3002',
        stt: '10:20:00',
        branchCode: '1',
        startStationName: '출발역',
        destinationStationName: '도착역',
      ),
    ];
    expect(calculate(mismatchedBranchRun), isNull);
    expect(calculate(const []), isNull);
    expect(
        calculate(
            _run(
              trainNumber: '3003',
              direction: 'IN',
              originDeparture: '10:00:00',
              destinationArrival: '10:20:00',
            ),
            tag: 'END'),
        isNull);
  });

  test('uses the previous service day for after-midnight appointment times',
      () {
    final appointmentAt = DateTime.utc(2026, 12, 24, 1, 10);
    final serviceStart = line2ServiceDayStartForAppointment(appointmentAt);
    final result = calculateAppointmentLine2Departure(
      timetable: _run(
        trainNumber: '4001',
        direction: 'IN',
        originDeparture: '24:50:00',
        destinationArrival: '25:05:00',
      ),
      originStation: '출발역',
      destinationStation: '도착역',
      weekTag: 'DAY',
      serviceDayStart: serviceStart,
      appointmentArrivalAt: appointmentAt,
    );

    expect(serviceStart, DateTime.utc(2026, 12, 23));
    expect(result?.trainDepartureAt, DateTime.utc(2026, 12, 24, 0, 50));
    expect(result?.destinationArrivalAt, DateTime.utc(2026, 12, 24, 1, 5));
  });

  test('selects only trains meeting the destination walking-time deadline', () {
    final result = calculateAppointmentLine2Departure(
      timetable: [
        ..._run(
          trainNumber: '5001',
          direction: 'IN',
          originDeparture: '10:00:00',
          destinationArrival: '10:20:00',
        ),
        ..._run(
          trainNumber: '5002',
          direction: 'IN',
          originDeparture: '10:15:00',
          destinationArrival: '10:35:00',
        ),
      ],
      originStation: '출발역',
      destinationStation: '도착역',
      weekTag: 'DAY',
      serviceDayStart: serviceDayStart,
      appointmentArrivalAt: DateTime.utc(2026, 12, 23, 10, 40),
      destinationWalkingMinutes: 10,
    );

    expect(result?.originRecord.trainNumber, '5001');
    expect(
        result?.destinationArrivalDeadline, DateTime.utc(2026, 12, 23, 10, 30));
  });

  test('subtracts origin walk and safety buffer once before boarding', () {
    final result = calculateAppointmentLine2Departure(
      timetable: _run(
        trainNumber: '6001',
        direction: 'IN',
        originDeparture: '10:00:00',
        destinationArrival: '10:20:00',
      ),
      originStation: '출발역',
      destinationStation: '도착역',
      weekTag: 'DAY',
      serviceDayStart: serviceDayStart,
      appointmentArrivalAt: DateTime.utc(2026, 12, 23, 10, 40),
      originWalkingMinutes: 7,
      safetyBufferMinutes: 5,
    );

    expect(result?.recommendedLeaveAt, DateTime.utc(2026, 12, 23, 9, 48));
  });

  test('service day changes at the first scheduled service time', () {
    expect(
      line2ServiceDayStartForAppointment(DateTime.utc(2026, 12, 24, 5, 29)),
      DateTime.utc(2026, 12, 23),
    );
    expect(
      line2ServiceDayStartForAppointment(DateTime.utc(2026, 12, 24, 5, 30)),
      DateTime.utc(2026, 12, 24),
    );
  });
}

List<Line2TimetableRecord> _run({
  required String trainNumber,
  required String direction,
  required String originDeparture,
  required String destinationArrival,
  String origin = '출발역',
  String destination = '도착역',
  String branchCode = '0',
}) =>
    [
      _record(
        rowNumber: 1,
        stationName: origin,
        direction: direction,
        trainNumber: trainNumber,
        departureTime: originDeparture,
        branchCode: branchCode,
        startStationName: origin,
        destinationStationName: destination,
      ),
      _record(
        rowNumber: 2,
        stationName: destination,
        direction: direction,
        trainNumber: trainNumber,
        stt: destinationArrival,
        branchCode: branchCode,
        startStationName: origin,
        destinationStationName: destination,
      ),
    ];

Line2TimetableRecord _record({
  required int rowNumber,
  required String stationName,
  required String direction,
  required String trainNumber,
  String stt = '',
  String departureTime = '',
  required String branchCode,
  required String startStationName,
  required String destinationStationName,
}) =>
    Line2TimetableRecord(
      rowNumber: rowNumber,
      lineCode: '2',
      stationCode: '$rowNumber',
      stationName: stationName,
      weekTag: 'DAY',
      directionTag: direction,
      branchCode: branchCode,
      trainNumber: trainNumber,
      stt: stt,
      departureTime: departureTime,
      startStationName: startStationName,
      destinationStationName: destinationStationName,
    );
