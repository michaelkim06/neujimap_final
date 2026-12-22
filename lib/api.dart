import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// 로컬 json-server 에서 GET 만 한다. POST · PUT · DELETE · 영구 저장 없음.
class Api {
  /// 안드로이드 에뮬레이터는 PC의 localhost 를 10.0.2.2 로 접근한다.
  /// 실제 기기라면: flutter run --dart-define=API_BASE=http://<PC IP>:3000
  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE');
    if (override.isNotEmpty) return override;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  // P01 로딩 상태를 시연할 수 있도록 일부러 0.8초 지연
  static const _fakeDelay = Duration(milliseconds: 800);

  static Future<List<dynamic>> _getList(String path) async {
    await Future<void>.delayed(_fakeDelay);
    final res = await http
        .get(Uri.parse('$baseUrl$path'))
        .timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    return jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
  }

  /// GET /appointments (예시 둘러보기: GET /sampleAppointments)
  static Future<List<Appointment>> appointments({bool sample = false}) async {
    final list = await _getList(sample ? '/sampleAppointments' : '/appointments');
    return list
        .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /routes?appointmentId=1&_sort=durationMin — 정렬은 서버가 한다
  static Future<List<RouteOption>> routes(int appointmentId, RouteSort sort) async {
    final list =
        await _getList('/routes?appointmentId=$appointmentId&_sort=${sort.field}');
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
