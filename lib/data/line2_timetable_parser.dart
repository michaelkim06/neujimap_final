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

/// A Line 2 station record from one raw WEEKTAG schedule.
class Line2TimetableRecord {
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

  const Line2TimetableRecord({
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

/// A station record whose source EDT field contains a departure time.
class Line2Departure extends Line2TimetableRecord {
  const Line2Departure({
    required super.rowNumber,
    required super.lineCode,
    required super.stationCode,
    required super.stationName,
    required super.weekTag,
    required super.directionTag,
    required super.branchCode,
    required super.trainNumber,
    required super.stt,
    required super.departureTime,
    required super.startStationName,
    required super.destinationStationName,
  });

  Line2Departure.fromRecord(Line2TimetableRecord record)
      : super(
          rowNumber: record.rowNumber,
          lineCode: record.lineCode,
          stationCode: record.stationCode,
          stationName: record.stationName,
          weekTag: record.weekTag,
          directionTag: record.directionTag,
          branchCode: record.branchCode,
          trainNumber: record.trainNumber,
          stt: record.stt,
          departureTime: record.departureTime,
          startStationName: record.startStationName,
          destinationStationName: record.destinationStationName,
        );
}

/// Streams Line 2 rows for the exact raw WEEKTAG value.
///
/// A leading UTF-8 BOM is accepted. Times are kept verbatim, so values such as
/// `24:10:00` are not rolled over to the next day.
Stream<Line2TimetableRecord> parseLine2TimetableRecords(
  Stream<String> csvChunks, {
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
    if (fields[1] != '2' || fields[4] != weekTag) {
      continue;
    }

    final sourceRowNumber = int.tryParse(fields[0]);
    if (sourceRowNumber == null) {
      throw FormatException('Invalid ROWNUM on CSV row $csvRowIndex.');
    }

    yield Line2TimetableRecord(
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

/// Streams actual EDT departures for one station and raw WEEKTAG value.
Stream<Line2Departure> parseLine2Departures(
  Stream<String> csvChunks, {
  required String stationName,
  required String weekTag,
}) async* {
  await for (final record
      in parseLine2TimetableRecords(csvChunks, weekTag: weekTag)) {
    if (record.stationName == stationName && record.departureTime.isNotEmpty) {
      yield Line2Departure.fromRecord(record);
    }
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
