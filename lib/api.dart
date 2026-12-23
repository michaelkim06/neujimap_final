import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// 로컬 json-server 통신 클라이언트 (GET / POST / PATCH / DELETE)
class Api {
  static const _override = String.fromEnvironment('API_BASE');
  static String? _resolvedAndroidBase;

  /// 안드로이드 에뮬레이터는 PC의 localhost 를 10.0.2.2 로 접근한다.
  /// 실제 기기라면:
  ///   1) flutter run --dart-define=API_BASE=http://<PC IP>:3000
  ///   2) 또는 adb reverse tcp:3000 tcp:3000 후 실행 (localhost:3000 자동 시도)
  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return _resolvedAndroidBase ?? 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  // P01 로딩 상태를 시연할 수 있도록 일부러 0.8초 지연
  static const _fakeDelay = Duration(milliseconds: 800);
  static const _jsonHeaders = {'Content-Type': 'application/json'};

  static List<String> get _candidateBases {
    if (_override.isNotEmpty) return [_override];
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      if (_resolvedAndroidBase != null) return [_resolvedAndroidBase!];
      return const ['http://localhost:3000', 'http://10.0.2.2:3000'];
    }
    return const ['http://localhost:3000'];
  }

  static Future<http.Response> _send(
    String method,
    String path, {
    required Future<http.Response> Function(Uri uri) execute,
    Set<int> okStatuses = const {200},
    bool delay = true,
  }) async {
    if (delay) await Future<void>.delayed(_fakeDelay);
    Object? lastError;
    for (final base in _candidateBases) {
      final uri = Uri.parse('$base$path');
      try {
        final res = await execute(uri).timeout(const Duration(seconds: 5));
        if (!okStatuses.contains(res.statusCode)) {
          throw Exception('HTTP ${res.statusCode}');
        }
        if (_override.isEmpty &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android) {
          _resolvedAndroidBase = base;
        }
        return res;
      } catch (e) {
        lastError = e;
        debugPrint('Api $method $uri failed: $e');
      }
    }
    if (_override.isEmpty &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      debugPrint(
        'Hint: Physical phones cannot reach 10.0.2.2. '
        'Run `adb reverse tcp:3000 tcp:3000` or pass '
        '--dart-define=API_BASE=http://<PC_LAN_IP>:3000',
      );
    }
    throw lastError!;
  }

  static Future<List<dynamic>> _getList(String path) async {
    final res = await _send('GET', path, execute: (uri) => http.get(uri));
    return jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
  }

  /// GET /appointments (예시 둘러보기: GET /sampleAppointments)
  static Future<List<Appointment>> appointments({bool sample = false}) async {
    final list =
        await _getList(sample ? '/sampleAppointments' : '/appointments');
    return list
        .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// POST /appointments — 새 일정 저장
  static Future<Appointment> createAppointment(Appointment appointment) async {
    final res = await _send(
      'POST',
      '/appointments',
      okStatuses: const {200, 201},
      delay: false,
      execute: (uri) => http.post(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(appointment.toCreateJson()),
      ),
    );
    return Appointment.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  /// PATCH /appointments/:id — 기존 일정 일부 필드 수정
  static Future<Appointment> patchAppointment(
    String id,
    Map<String, dynamic> fields,
  ) async {
    final res = await _send(
      'PATCH',
      '/appointments/$id',
      okStatuses: const {200},
      delay: false,
      execute: (uri) => http.patch(
        uri,
        headers: _jsonHeaders,
        body: jsonEncode(fields),
      ),
    );
    return Appointment.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  /// DELETE /appointments/:id — 기존 일정 삭제
  static Future<void> deleteAppointment(String id) async {
    final normalizedId = id.trim();
    if (normalizedId.isEmpty) {
      throw ArgumentError.value(id, 'id');
    }
    await _send(
      'DELETE',
      '/appointments/${Uri.encodeComponent(normalizedId)}',
      okStatuses: const {200, 204},
      delay: false,
      execute: (uri) => http.delete(uri),
    );
  }

  /// GET /routes?appointmentId=1&_sort=durationMin — 정렬은 서버가 한다
  static Future<List<RouteOption>> routes(
    String appointmentId,
    RouteSort sort,
  ) async {
    final list = await _getList(
        '/routes?appointmentId=$appointmentId&_sort=${sort.field}');
    return list
        .map((e) => RouteOption.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /lastTrains
  static Future<LastTrain?> lastTrain() async {
    final list = await _getList('/lastTrains');
    if (list.isEmpty) return null;
    return LastTrain.fromJson(list.first as Map<String, dynamic>);
  }

  /// GET /addresses — 검색어 필터는 화면 표시용으로만 사용
  static Future<List<Address>> addresses() async {
    final list = await _getList('/addresses');
    return list
        .map((e) => Address.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
