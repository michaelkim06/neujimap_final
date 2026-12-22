import 'package:flutter/services.dart';

import 'line2_timetable_parser.dart';

abstract interface class Line2TimetableRepository {
  Future<List<Line2TimetableRecord>> recordsFor(String weekTag);
}

class AssetLine2TimetableRepository implements Line2TimetableRepository {
  static const _assetPaths = {
    'DAY': 'assets/data/line2_DAY.csv',
    'SAT': 'assets/data/line2_SAT.csv',
    'END': 'assets/data/line2_END.csv',
    '': 'assets/data/line2_BLANK.csv',
  };

  final Future<String> Function(String assetPath) _loadAsset;
  final Map<String, Future<List<Line2TimetableRecord>>> _cache = {};

  AssetLine2TimetableRepository({
    Future<String> Function(String assetPath)? loadAsset,
  }) : _loadAsset = loadAsset ?? _loadRootAsset;

  static Future<String> _loadRootAsset(String assetPath) =>
      rootBundle.loadString(assetPath);

  @override
  Future<List<Line2TimetableRecord>> recordsFor(String weekTag) async {
    final assetPath = _assetPaths[weekTag];
    if (assetPath == null) {
      throw ArgumentError.value(weekTag, 'weekTag', 'Unknown source category.');
    }

    final cached = _cache[weekTag];
    if (cached != null) return cached;

    final future = _loadRecords(assetPath, weekTag);
    _cache[weekTag] = future;
    try {
      return await future;
    } catch (_) {
      if (identical(_cache[weekTag], future)) _cache.remove(weekTag);
      rethrow;
    }
  }

  Future<List<Line2TimetableRecord>> _loadRecords(
    String assetPath,
    String weekTag,
  ) async {
    final contents = await _loadAsset(assetPath);
    final records = await parseLine2TimetableRecords(
      Stream<String>.value(contents),
      weekTag: weekTag,
    ).toList();
    if (records.isEmpty) {
      throw StateError('No Line 2 records for source category "$weekTag".');
    }
    return List.unmodifiable(records);
  }
}
