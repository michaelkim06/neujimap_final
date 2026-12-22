import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/line2_timetable_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled assets preserve every raw Line 2 service category', () async {
    const expectedCounts = {
      'DAY': 23363,
      'SAT': 19253,
      'END': 19245,
      '': 14927,
    };
    final repository = AssetLine2TimetableRepository();

    for (final entry in expectedCounts.entries) {
      final records = await repository.recordsFor(entry.key);
      expect(records, hasLength(entry.value));
      expect(records.every((record) => record.weekTag == entry.key), isTrue);
      expect(records.every((record) => record.lineCode == '2'), isTrue);
      expect(
          records.map((record) => record.stationName).toSet(), hasLength(51));
    }
  });

  test('caches each category and rejects unsupported source codes', () async {
    var loads = 0;
    final repository = AssetLine2TimetableRepository(
      loadAsset: (path) async {
        loads++;
        return rootBundle.loadString(path);
      },
    );

    final first = await repository.recordsFor('DAY');
    final second = await repository.recordsFor('DAY');
    expect(identical(first, second), isTrue);
    expect(loads, 1);

    await repository.recordsFor('');
    expect(loads, 2);
    await expectLater(repository.recordsFor('HOLIDAY'), throwsArgumentError);
  });

  test('removes a failed category load from the cache so it can be retried',
      () async {
    var attempts = 0;
    final repository = AssetLine2TimetableRepository(
      loadAsset: (path) async {
        attempts++;
        if (attempts == 1) throw StateError('temporary asset read failure');
        return rootBundle.loadString(path);
      },
    );

    await expectLater(repository.recordsFor('DAY'), throwsStateError);
    expect(await repository.recordsFor('DAY'), isNotEmpty);
    expect(attempts, 2);
  });
}
