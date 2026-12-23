import 'line2_timetable_parser.dart';

const line2ServiceDayStartTime = Duration(hours: 5, minutes: 30);

class AppointmentLine2DepartureRecommendation {
  final Line2TimetableRecord originRecord;
  final Line2TimetableRecord destinationRecord;
  final DateTime recommendedLeaveAt;
  final DateTime trainDepartureAt;
  final DateTime destinationArrivalAt;
  final DateTime destinationArrivalDeadline;
  final int originWalkingMinutes;
  final int destinationWalkingMinutes;
  final int safetyBufferMinutes;

  const AppointmentLine2DepartureRecommendation({
    required this.originRecord,
    required this.destinationRecord,
    required this.recommendedLeaveAt,
    required this.trainDepartureAt,
    required this.destinationArrivalAt,
    required this.destinationArrivalDeadline,
    required this.originWalkingMinutes,
    required this.destinationWalkingMinutes,
    required this.safetyBufferMinutes,
  });
}

DateTime line2ServiceDayStartForAppointment(DateTime appointmentArrivalAt) {
  final calendarDay = appointmentArrivalAt.isUtc
      ? DateTime.utc(
          appointmentArrivalAt.year,
          appointmentArrivalAt.month,
          appointmentArrivalAt.day,
        )
      : DateTime(
          appointmentArrivalAt.year,
          appointmentArrivalAt.month,
          appointmentArrivalAt.day,
        );
  final timeOfDay = Duration(
    hours: appointmentArrivalAt.hour,
    minutes: appointmentArrivalAt.minute,
    seconds: appointmentArrivalAt.second,
  );
  // Bundled schedules begin at 05:30; earlier appointments use prior-day 24:xx.
  return timeOfDay < line2ServiceDayStartTime
      ? calendarDay.subtract(const Duration(days: 1))
      : calendarDay;
}

/// Finds the latest direct circular Line 2 train arriving before the meeting
/// deadline. Branch services and unsupported schedule categories are excluded.
AppointmentLine2DepartureRecommendation? calculateAppointmentLine2Departure({
  required Iterable<Line2TimetableRecord> timetable,
  required String originStation,
  required String destinationStation,
  required String weekTag,
  required DateTime serviceDayStart,
  required DateTime appointmentArrivalAt,
  int originWalkingMinutes = 0,
  int destinationWalkingMinutes = 0,
  int safetyBufferMinutes = 5,
}) {
  if (originWalkingMinutes < 0 ||
      destinationWalkingMinutes < 0 ||
      safetyBufferMinutes < 0) {
    throw ArgumentError('Walking and safety minutes must not be negative.');
  }
  if (serviceDayStart.hour != 0 ||
      serviceDayStart.minute != 0 ||
      serviceDayStart.second != 0 ||
      serviceDayStart.millisecond != 0 ||
      serviceDayStart.microsecond != 0) {
    throw ArgumentError.value(
      serviceDayStart,
      'serviceDayStart',
      'Must be midnight.',
    );
  }
  if ((weekTag != 'DAY' && weekTag != 'SAT') ||
      originStation.trim().isEmpty ||
      destinationStation.trim().isEmpty ||
      originStation == destinationStation) {
    return null;
  }

  final destinationArrivalDeadline = appointmentArrivalAt
      .subtract(Duration(minutes: destinationWalkingMinutes));
  final arrivalsByRun = <_AppointmentTrainRunKey, List<Line2TimetableRecord>>{};

  for (final record in timetable) {
    if (record.lineCode != '2' ||
        record.weekTag != weekTag ||
        !_isCircularDirection(record.directionTag) ||
        record.trainNumber.isEmpty ||
        record.stationName != destinationStation ||
        record.stt.isEmpty) {
      continue;
    }
    arrivalsByRun
        .putIfAbsent(_AppointmentTrainRunKey.from(record), () => [])
        .add(record);
  }

  AppointmentLine2DepartureRecommendation? best;
  for (final originRecord in timetable) {
    if (originRecord.lineCode != '2' ||
        originRecord.weekTag != weekTag ||
        !_isCircularDirection(originRecord.directionTag) ||
        originRecord.trainNumber.isEmpty ||
        originRecord.stationName != originStation ||
        originRecord.departureTime.isEmpty) {
      continue;
    }

    final trainDepartureAt = serviceDayStart.add(
      _parseServiceTime(originRecord.departureTime),
    );
    final destinationRecords =
        arrivalsByRun[_AppointmentTrainRunKey.from(originRecord)];
    if (destinationRecords == null) continue;

    Line2TimetableRecord? verifiedDestinationRecord;
    DateTime? destinationArrivalAt;
    for (final record in destinationRecords) {
      final arrivalAt = serviceDayStart.add(_parseServiceTime(record.stt));
      if (!arrivalAt.isAfter(trainDepartureAt) ||
          arrivalAt.isAfter(destinationArrivalDeadline)) {
        continue;
      }
      if (destinationArrivalAt == null ||
          arrivalAt.isBefore(destinationArrivalAt)) {
        verifiedDestinationRecord = record;
        destinationArrivalAt = arrivalAt;
      }
    }
    if (verifiedDestinationRecord == null || destinationArrivalAt == null) {
      continue;
    }

    if (best == null || trainDepartureAt.isAfter(best.trainDepartureAt)) {
      best = AppointmentLine2DepartureRecommendation(
        originRecord: originRecord,
        destinationRecord: verifiedDestinationRecord,
        trainDepartureAt: trainDepartureAt,
        destinationArrivalAt: destinationArrivalAt,
        destinationArrivalDeadline: destinationArrivalDeadline,
        originWalkingMinutes: originWalkingMinutes,
        destinationWalkingMinutes: destinationWalkingMinutes,
        safetyBufferMinutes: safetyBufferMinutes,
        recommendedLeaveAt: trainDepartureAt
            .subtract(Duration(minutes: originWalkingMinutes))
            .subtract(Duration(minutes: safetyBufferMinutes)),
      );
    }
  }
  return best;
}

bool _isCircularDirection(String directionTag) =>
    directionTag == 'IN' || directionTag == 'OUT';

Duration _parseServiceTime(String value) {
  final parts = value.split(':');
  if (parts.length != 3) {
    throw FormatException('Invalid Line 2 service time: $value');
  }
  final hours = int.tryParse(parts[0]);
  final minutes = int.tryParse(parts[1]);
  final seconds = int.tryParse(parts[2]);
  if (hours == null ||
      minutes == null ||
      seconds == null ||
      hours < 0 ||
      minutes < 0 ||
      minutes > 59 ||
      seconds < 0 ||
      seconds > 59) {
    throw FormatException('Invalid Line 2 service time: $value');
  }
  return Duration(hours: hours, minutes: minutes, seconds: seconds);
}

class _AppointmentTrainRunKey {
  final String lineCode;
  final String weekTag;
  final String directionTag;
  final String branchCode;
  final String trainNumber;
  final String startStationName;
  final String destinationStationName;

  const _AppointmentTrainRunKey({
    required this.lineCode,
    required this.weekTag,
    required this.directionTag,
    required this.branchCode,
    required this.trainNumber,
    required this.startStationName,
    required this.destinationStationName,
  });

  factory _AppointmentTrainRunKey.from(Line2TimetableRecord record) =>
      _AppointmentTrainRunKey(
        lineCode: record.lineCode,
        weekTag: record.weekTag,
        directionTag: record.directionTag,
        branchCode: record.branchCode,
        trainNumber: record.trainNumber,
        startStationName: record.startStationName,
        destinationStationName: record.destinationStationName,
      );

  @override
  bool operator ==(Object other) =>
      other is _AppointmentTrainRunKey &&
      lineCode == other.lineCode &&
      weekTag == other.weekTag &&
      directionTag == other.directionTag &&
      branchCode == other.branchCode &&
      trainNumber == other.trainNumber &&
      startStationName == other.startStationName &&
      destinationStationName == other.destinationStationName;

  @override
  int get hashCode => Object.hash(
        lineCode,
        weekTag,
        directionTag,
        branchCode,
        trainNumber,
        startStationName,
        destinationStationName,
      );
}
