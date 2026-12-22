import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/line2_last_train_calculator.dart';
import 'package:neujimap_v2/data/line2_timetable_parser.dart';

void main() {
  late List<Line2TimetableRecord> weekdayRecords;
  late List<Line2TimetableRecord> saturdayRecords;

  setUpAll(() async {
    weekdayRecords = await _loadTimetable('DAY');
    saturdayRecords = await _loadTimetable('SAT');
  });

  test('weekday branch train reaches its destination after midnight', () {
    final serviceDayStart = DateTime.utc(2026, 12, 23);
    final now = serviceDayStart.add(const Duration(hours: 24, minutes: 15));

    final result = calculateLastTrainRecommendation(
      timetable: weekdayRecords,
      originStation: '성수',
      destinationStation: '신설동',
      weekTag: 'DAY',
      walkingMinutes: 7,
      serviceDayStart: serviceDayStart,
      now: now,
    );

    expect(result, isNotNull);
    expect(result!.originRecord.trainNumber, '1725');
    expect(result.originRecord.departureTime, '24:51:00');
    expect(result.destinationRecord.stt, '25:00:00');
    expect(
      result.trainDepartureAt,
      serviceDayStart.add(const Duration(hours: 24, minutes: 51)),
    );
    expect(
      result.destinationArrivalAt,
      serviceDayStart.add(const Duration(hours: 25)),
    );
    expect(
      result.recommendedLeaveAt,
      serviceDayStart.add(const Duration(hours: 24, minutes: 39)),
    );
  });

  test('Saturday uses its own raw schedule rather than weekday departures', () {
    final serviceDayStart = DateTime.utc(2026, 12, 26);
    final result = calculateLastTrainRecommendation(
      timetable: saturdayRecords,
      originStation: '성수',
      destinationStation: '신설동',
      weekTag: 'SAT',
      walkingMinutes: 7,
      serviceDayStart: serviceDayStart,
      now: serviceDayStart.add(const Duration(hours: 23)),
    );

    expect(result, isNotNull);
    expect(result!.originRecord.trainNumber, '1707');
    expect(result.originRecord.departureTime, '23:51:00');
    expect(result.destinationRecord.stt, '24:00:00');
    expect(
      result.recommendedLeaveAt,
      serviceDayStart.add(const Duration(hours: 23, minutes: 39)),
    );
  });

  test('circular-line destination is verified on the same train run', () {
    final serviceDayStart = DateTime.utc(2026, 12, 23);
    final result = calculateLastTrainRecommendation(
      timetable: weekdayRecords,
      originStation: '강남',
      destinationStation: '성수',
      weekTag: 'DAY',
      walkingMinutes: 0,
      serviceDayStart: serviceDayStart,
      now: serviceDayStart.add(const Duration(hours: 24)),
    );

    expect(result, isNotNull);
    expect(result!.originRecord.trainNumber, '2513');
    expect(result.originRecord.directionTag, 'IN');
    expect(result.originRecord.departureTime, '24:38:00');
    expect(result.destinationRecord.stt, '25:00:00');
    expect(
      result.recommendedLeaveAt,
      serviceDayStart.add(const Duration(hours: 24, minutes: 33)),
    );
  });

  test('weekday Sinchon to Konkuk University has a future verified train', () {
    final serviceDayStart = DateTime.utc(2026, 12, 23);
    final withoutCurrentTimeFilter = calculateLastTrainRecommendation(
      timetable: weekdayRecords,
      originStation: '신촌',
      destinationStation: '건대입구',
      weekTag: 'DAY',
      walkingMinutes: 10,
      serviceDayStart: serviceDayStart,
      now: serviceDayStart,
    );
    final atCurrentTime = calculateLastTrainRecommendation(
      timetable: weekdayRecords,
      originStation: '신촌',
      destinationStation: '건대입구',
      weekTag: 'DAY',
      walkingMinutes: 10,
      serviceDayStart: serviceDayStart,
      now: serviceDayStart.add(
        const Duration(hours: 1, minutes: 44, seconds: 56),
      ),
    );

    expect(withoutCurrentTimeFilter, isNotNull);
    expect(atCurrentTime, isNotNull);
    expect(atCurrentTime!.originRecord.rowNumber, 181885);
    expect(atCurrentTime.originRecord.trainNumber, '2513');
    expect(atCurrentTime.originRecord.directionTag, 'IN');
    expect(atCurrentTime.originRecord.departureTime, '23:56:00');
    expect(atCurrentTime.destinationRecord.rowNumber, 137462);
    expect(atCurrentTime.destinationRecord.stt, '24:58:00');

    final previousServiceDay = calculateLastTrainRecommendation(
      timetable: weekdayRecords,
      originStation: '신촌',
      destinationStation: '건대입구',
      weekTag: 'DAY',
      walkingMinutes: 10,
      serviceDayStart: DateTime.utc(2026, 12, 22),
      now: serviceDayStart.add(
        const Duration(hours: 1, minutes: 44, seconds: 56),
      ),
    );
    expect(previousServiceDay, isNull);
  });

  test('does not recommend an unsupported direct route or missed train', () {
    final serviceDayStart = DateTime.utc(2026, 12, 23);
    final now = serviceDayStart.add(const Duration(hours: 23));

    expect(
      calculateLastTrainRecommendation(
        timetable: weekdayRecords,
        originStation: '성수',
        destinationStation: '까치산',
        weekTag: 'DAY',
        walkingMinutes: 7,
        serviceDayStart: serviceDayStart,
        now: now,
      ),
      isNull,
    );
    expect(
      calculateLastTrainRecommendation(
        timetable: weekdayRecords,
        originStation: '성수',
        destinationStation: '신설동',
        weekTag: 'DAY',
        walkingMinutes: 0,
        serviceDayStart: serviceDayStart,
        now: serviceDayStart.add(const Duration(hours: 24, minutes: 47)),
      ),
      isNull,
    );
  });
}

Future<List<Line2TimetableRecord>> _loadTimetable(String weekTag) async {
  final files = Directory('data')
      .listSync()
      .whereType<File>()
      .where((file) => file.path.toLowerCase().endsWith('.csv'))
      .toList();
  expect(files, hasLength(1));
  return parseLine2TimetableRecords(
    files.single.openRead().transform(utf8.decoder),
    weekTag: weekTag,
  ).toList();
}
