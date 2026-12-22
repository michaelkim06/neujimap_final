import 'line2_timetable_parser.dart';

const line2SafetyBuffer = Duration(minutes: 5);

class Line2LastTrainRecommendation {
  final Line2TimetableRecord originRecord;
  final Line2TimetableRecord destinationRecord;
  final DateTime recommendedLeaveAt;
  final DateTime trainDepartureAt;
  final DateTime destinationArrivalAt;

  const Line2LastTrainRecommendation({
    required this.originRecord,
    required this.destinationRecord,
    required this.recommendedLeaveAt,
    required this.trainDepartureAt,
    required this.destinationArrivalAt,
  });
}

/// Finds the latest direct Line 2 train that can be boarded and reaches the
/// requested station in the exact raw WEEKTAG schedule.
///
/// [serviceDayStart] is midnight for the date represented by [weekTag]. Times
/// after midnight remain offsets from that date, so `24:30:00` is one day plus
/// 30 minutes. Callers must supply the correct source WEEKTAG; this function
/// does not guess whether `END` or a blank tag means a holiday.
Line2LastTrainRecommendation? calculateLastTrainRecommendation({
  required Iterable<Line2TimetableRecord> timetable,
  required String originStation,
  required String destinationStation,
  required String weekTag,
  required int walkingMinutes,
  required DateTime serviceDayStart,
  required DateTime now,
}) {
  if (originStation.trim().isEmpty || destinationStation.trim().isEmpty) {
    throw ArgumentError('Origin and destination stations are required.');
  }
  if (originStation == destinationStation) {
    throw ArgumentError('Origin and destination stations must differ.');
  }
  if (walkingMinutes < 0) {
    throw ArgumentError.value(walkingMinutes, 'walkingMinutes');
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
  if (now.isBefore(serviceDayStart)) {
    throw ArgumentError.value(now, 'now', 'Must not precede serviceDayStart.');
  }

  final earliestBoardableDeparture =
      now.add(Duration(minutes: walkingMinutes)).add(line2SafetyBuffer);
  final arrivalsByRun = <_TrainRunKey, List<Line2TimetableRecord>>{};

  for (final record in timetable) {
    if (record.lineCode != '2' ||
        record.weekTag != weekTag ||
        record.stationName != destinationStation ||
        record.stt.isEmpty) {
      continue;
    }
    arrivalsByRun.putIfAbsent(_TrainRunKey.from(record), () => []).add(record);
  }

  Line2LastTrainRecommendation? best;
  for (final originRecord in timetable) {
    if (originRecord.lineCode != '2' ||
        originRecord.weekTag != weekTag ||
        originRecord.stationName != originStation ||
        originRecord.departureTime.isEmpty) {
      continue;
    }

    final trainDepartureAt = _timeOnDate(
      serviceDayStart,
      _parseServiceTime(originRecord.departureTime),
    );
    if (trainDepartureAt.isBefore(earliestBoardableDeparture)) continue;

    final destinationRecords = arrivalsByRun[_TrainRunKey.from(originRecord)];
    if (destinationRecords == null) continue;

    Line2TimetableRecord? verifiedDestinationRecord;
    DateTime? destinationArrivalAt;
    for (final record in destinationRecords) {
      final arrivalAt =
          _timeOnDate(serviceDayStart, _parseServiceTime(record.stt));
      if (!arrivalAt.isAfter(trainDepartureAt)) continue;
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
      best = Line2LastTrainRecommendation(
        originRecord: originRecord,
        destinationRecord: verifiedDestinationRecord,
        trainDepartureAt: trainDepartureAt,
        destinationArrivalAt: destinationArrivalAt,
        recommendedLeaveAt: trainDepartureAt
            .subtract(Duration(minutes: walkingMinutes))
            .subtract(line2SafetyBuffer),
      );
    }
  }
  return best;
}

DateTime _timeOnDate(DateTime serviceDayStart, Duration offset) =>
    serviceDayStart.add(offset);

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

class _TrainRunKey {
  final String lineCode;
  final String weekTag;
  final String directionTag;
  final String branchCode;
  final String trainNumber;
  final String startStationName;
  final String destinationStationName;

  const _TrainRunKey({
    required this.lineCode,
    required this.weekTag,
    required this.directionTag,
    required this.branchCode,
    required this.trainNumber,
    required this.startStationName,
    required this.destinationStationName,
  });

  factory _TrainRunKey.from(Line2TimetableRecord record) => _TrainRunKey(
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
      other is _TrainRunKey &&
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
