import 'package:csv/csv.dart';

const _line2Headers = [
  'ROWNUM',
  'LINE',
  'SI_ID',
  'STATION_NM',
  'WEEKTAG',
  'INOUTTAG',
  'GUBHANG',
  'TRAIN_NO',
  'STT',
  'EDT',
  'ST_STT_NM',
  'ED_STT_NM',
];

/// A station departure as represented by one source CSV row.
class Line2Departure {
  final int rowNumber;
  final String lineCode;
  final String stationCode;
  final String stationName;
  final String weekTag;
  final String directionTag;
  final String branchCode;
  final String trainNumber;
  final String stt;
  final String departureTime;
  final String startStationName;
  final String destinationStationName;

  const Line2Departure({
    required this.rowNumber,
    required this.lineCode,
    required this.stationCode,
    required this.stationName,
    required this.weekTag,
    required this.directionTag,
    required this.branchCode,
    required this.trainNumber,
    required this.stt,
    required this.departureTime,
    required this.startStationName,
    required this.destinationStationName,
  });

  List<String> toSourceValues() => [
        rowNumber.toString(),
        lineCode,
        stationCode,
        stationName,
        weekTag,
        directionTag,
        branchCode,
        trainNumber,
        stt,
        departureTime,
        startStationName,
        destinationStationName,
      ];
}

/// Streams Line 2 departures for one station and one raw WEEKTAG value.
///
/// A leading UTF-8 BOM is accepted. Times are kept verbatim, so values such as
/// `24:10:00` are not rolled over to the next day.
Stream<Line2Departure> parseLine2Departures(
  Stream<String> csvChunks, {
  required String stationName,
  required String weekTag,
}) async* {
  var csvRowIndex = 0;
  var hasHeader = false;

  await for (final rawFields in _withoutLeadingBom(csvChunks)
      .transform(Csv(autoDetect: false).decoder)) {
    csvRowIndex++;
    final fields = rawFields.map((value) => value.toString()).toList();

    if (!hasHeader) {
      if (!_sameFields(fields, _line2Headers)) {
        throw const FormatException('Unexpected timetable CSV header.');
      }
      hasHeader = true;
      continue;
    }

    if (fields.length != _line2Headers.length) {
      throw FormatException(
        'Expected ${_line2Headers.length} columns on row $csvRowIndex, '
        'found ${fields.length}.',
      );
    }
    if (fields[1] != '2' ||
        fields[3] != stationName ||
        fields[4] != weekTag ||
        fields[9].isEmpty) {
      continue;
    }

    final sourceRowNumber = int.tryParse(fields[0]);
    if (sourceRowNumber == null) {
      throw FormatException('Invalid ROWNUM on CSV row $csvRowIndex.');
    }

    yield Line2Departure(
      rowNumber: sourceRowNumber,
      lineCode: fields[1],
      stationCode: fields[2],
      stationName: fields[3],
      weekTag: fields[4],
      directionTag: fields[5],
      branchCode: fields[6],
      trainNumber: fields[7],
      stt: fields[8],
      departureTime: fields[9],
      startStationName: fields[10],
      destinationStationName: fields[11],
    );
  }

  if (!hasHeader) {
    throw const FormatException('Timetable CSV is empty.');
  }
}

Stream<String> _withoutLeadingBom(Stream<String> chunks) async* {
  var atStart = true;
  await for (var chunk in chunks) {
    if (atStart && chunk.isNotEmpty) {
      atStart = false;
      if (chunk.startsWith('\uFEFF')) chunk = chunk.substring(1);
    }
    yield chunk;
  }
}

bool _sameFields(List<String> actual, List<String> expected) {
  if (actual.length != expected.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (actual[i] != expected[i]) return false;
  }
  return true;
}
