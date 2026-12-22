import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

abstract interface class DepartureAlarmService {
  Future<void> scheduleDeparture({
    required DateTime recommendedLeaveAt,
    required String originStation,
    required String destinationStation,
  });

  Future<void> cancelDeparture();
}

class DepartureAlarmException implements Exception {
  final String message;

  const DepartureAlarmException(this.message);

  @override
  String toString() => message;
}

class AndroidLocalDepartureAlarmService implements DepartureAlarmService {
  static const _notificationId = 2202;
  static const _channelId = 'departure_alarm';
  static timezone.Location? _seoulLocation;

  final FlutterLocalNotificationsPlugin _notifications;
  bool _initialized = false;

  AndroidLocalDepartureAlarmService({
    FlutterLocalNotificationsPlugin? notifications,
  }) : _notifications = notifications ?? FlutterLocalNotificationsPlugin();

  static timezone.Location get _location {
    final existing = _seoulLocation;
    if (existing != null) return existing;

    timezone_data.initializeTimeZones();
    return _seoulLocation = timezone.getLocation('Asia/Seoul');
  }

  @override
  Future<void> scheduleDeparture({
    required DateTime recommendedLeaveAt,
    required String originStation,
    required String destinationStation,
  }) async {
    _ensureAndroid();
    final scheduledAt =
        validateDepartureAlarmTime(recommendedLeaveAt, now: DateTime.now());

    await _initialize();
    final android = _androidPlugin;
    final notificationPermission =
        await android.requestNotificationsPermission();
    if (notificationPermission == false ||
        await android.areNotificationsEnabled() == false) {
      throw const DepartureAlarmException(
        '알림 권한이 없어 알람을 설정하지 못했습니다. Android 설정에서 알림을 허용한 뒤 다시 시도해 주세요.',
      );
    }

    if (await android.canScheduleExactNotifications() != true) {
      await android.requestExactAlarmsPermission();
      if (await android.canScheduleExactNotifications() != true) {
        throw const DepartureAlarmException(
          '정확한 시각에 알림을 예약하려면 Android 설정에서 알람 및 리마인더 권한을 허용한 뒤 다시 시도해 주세요.',
        );
      }
    }

    await _notifications.zonedSchedule(
      _notificationId,
      '지금 출발할 시간이에요',
      '$originStation에서 $destinationStation(으)로 가는 막차를 놓치지 않도록 지금 출발해 주세요.',
      scheduledAt,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          '출발 알림',
          channelDescription: '막차를 타기 위해 권장 출발 시각에 알려드려요.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancelDeparture() async {
    _ensureAndroid();
    await _initialize();
    await _notifications.cancel(_notificationId);
  }

  AndroidFlutterLocalNotificationsPlugin get _androidPlugin {
    final android = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      throw const DepartureAlarmException(
        'Android 알림 기능을 사용할 수 없습니다.',
      );
    }
    return android;
  }

  void _ensureAndroid() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw const DepartureAlarmException(
        '알람 설정은 Android 앱에서만 지원합니다.',
      );
    }
  }

  Future<void> _initialize() async {
    if (_initialized) return;
    final initialized = await _notifications.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    if (initialized == false) {
      throw const DepartureAlarmException('Android 알림 기능을 초기화하지 못했습니다.');
    }
    _initialized = true;
  }
}

timezone.TZDateTime seoulNotificationTime(DateTime seoulWallClock) =>
    timezone.TZDateTime(
      AndroidLocalDepartureAlarmService._location,
      seoulWallClock.year,
      seoulWallClock.month,
      seoulWallClock.day,
      seoulWallClock.hour,
      seoulWallClock.minute,
      seoulWallClock.second,
      seoulWallClock.millisecond,
      seoulWallClock.microsecond,
    );

timezone.TZDateTime validateDepartureAlarmTime(
  DateTime seoulWallClock, {
  required DateTime now,
}) {
  final scheduledAt = seoulNotificationTime(seoulWallClock);
  if (!scheduledAt.isAfter(
    timezone.TZDateTime.from(
      now,
      AndroidLocalDepartureAlarmService._location,
    ),
  )) {
    throw const DepartureAlarmException(
      '권장 출발 시각이 지나 알람을 설정할 수 없습니다.',
    );
  }
  return scheduledAt;
}
