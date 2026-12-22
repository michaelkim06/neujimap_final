import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/line2_timetable_parser.dart';

void main() {
  test('Line 2 departures match the source CSV at Seongsu on DAY', () async {
    final csvFiles = Directory('data')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.toLowerCase().endsWith('.csv'))
        .toList();
    expect(csvFiles, hasLength(1));
    final source = csvFiles.single;

    final actual = await parseLine2Departures(
      source.openRead().transform(utf8.decoder),
      stationName: '성수',
      weekTag: 'DAY',
    ).toList();

    final expected = <List<String>>[];
    var isHeader = true;
    await for (final rawFields in source
        .openRead()
        .transform(utf8.decoder)
        .transform(Csv(autoDetect: false).decoder)) {
      final fields =
          rawFields.map((value) => value.toString()).toList(growable: false);
      if (isHeader) {
        isHeader = false;
        continue;
      }
      if (fields[1] == '2' &&
          fields[3] == '성수' &&
          fields[4] == 'DAY' &&
          fields[9].isNotEmpty) {
        expected.add([
          fields[0],
          fields[1],
          fields[2],
          fields[3],
          fields[4],
          fields[5],
          fields[6],
          fields[7],
          fields[8],
          fields[9],
          fields[10],
          fields[11],
        ]);
      }
    }

    final actualSourceRows = actual
        .map((departure) => jsonEncode(departure.toSourceValues()))
        .toList();
    final expectedSourceRows = expected.map(jsonEncode).toList();
    expect(actualSourceRows, orderedEquals(expectedSourceRows));
    expect(actual.map((departure) => departure.directionTag).toSet(),
        containsAll(['IN', 'OUT', 'DOWN']));
    expect(
      actual.any(
        (departure) =>
            departure.directionTag == 'DOWN' &&
            departure.destinationStationName == '신설동',
      ),
      isTrue,
    );
    expect(
      actual.every((departure) => departure.departureTime.isNotEmpty),
      isTrue,
    );
  });

  test('Line 2 parser preserves after-midnight source times', () async {
    final csvFiles = Directory('data')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.toLowerCase().endsWith('.csv'))
        .toList();
    final source = csvFiles.single;

    final departures = await parseLine2Departures(
      source.openRead().transform(utf8.decoder),
      stationName: '강남',
      weekTag: 'DAY',
    ).toList();

    expect(
      departures.any((departure) =>
          departure.departureTime.startsWith('24:') ||
          departure.departureTime.startsWith('25:')),
      isTrue,
    );
  });
}
