import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

abstract interface class DepartureAlarmService {
  Future<void> scheduleDeparture({
    required DateTime recommendedLeaveAt,
    required String originStation,
    required String destinationStation,
  });

  Future<void> scheduleAppointmentDeparture({
    required String appointmentId,
    required String appointmentTitle,
    required DateTime recommendedLeaveAt,
  });

  Future<void> cancelAppointmentDeparture({
    required String appointmentId,
  });

  Future<bool> hasAppointmentDeparture({
    required String appointmentId,
  });

  Future<void> scheduleTestNotification();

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
  static const _testNotificationId = 2203;
  static const _channelId = 'departure_alarm';
  static const _testChannelId = 'departure_alarm_test';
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
  Future<void> scheduleTestNotification() async {
    _ensureAndroid();
    await _initialize();
    final android = _androidPlugin;
    final notificationPermission =
        await android.requestNotificationsPermission();
    if (notificationPermission == false ||
        await android.areNotificationsEnabled() == false) {
      throw const DepartureAlarmException(
        '알림 권한이 없어 테스트 알림을 예약하지 못했습니다. Android 설정에서 알림을 허용한 뒤 다시 시도해 주세요.',
      );
    }

    if (await android.canScheduleExactNotifications() != true) {
      await android.requestExactAlarmsPermission();
      if (await android.canScheduleExactNotifications() != true) {
        throw const DepartureAlarmException(
          '정확한 알람 권한이 없어 테스트 알림을 예약하지 못했습니다. Android 설정에서 알람 및 리마인더를 허용한 뒤 다시 시도해 주세요.',
        );
      }
    }

    final scheduledAt = seoulNotificationTime(
      DateTime.now().add(const Duration(seconds: 10)),
    );
    try {
      await _notifications.zonedSchedule(
        _testNotificationId,
        '늦지맵 테스트 알림',
        '테스트 알림입니다. 실제 막차 출발 알람과 별도입니다.',
        scheduledAt,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _testChannelId,
            '테스트 알림',
            channelDescription: '개발 중 알림 기능을 확인합니다. 실제 출발 알람과 별도입니다.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on PlatformException catch (error) {
      final details = '${error.code} ${error.message ?? ''}'.toLowerCase();
      if (details.contains('exact')) {
        throw const DepartureAlarmException(
          'Android의 정확한 알람 제한으로 테스트 알림을 예약하지 못했습니다. 알람 및 리마인더 권한을 확인해 주세요.',
        );
      }
      throw DepartureAlarmException(
        '테스트 알림을 예약하지 못했습니다: ${error.message ?? error.code}',
      );
    }
  }

  @override
  Future<void> scheduleAppointmentDeparture({
    required String appointmentId,
    required String appointmentTitle,
    required DateTime recommendedLeaveAt,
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
        '알림 권한이 없어 약속 알람을 설정하지 못했습니다. Android 설정에서 알림을 허용한 뒤 다시 시도해 주세요.',
      );
    }

    if (await android.canScheduleExactNotifications() != true) {
      await android.requestExactAlarmsPermission();
      if (await android.canScheduleExactNotifications() != true) {
        throw const DepartureAlarmException(
          '정확한 시각에 약속 알람을 예약하려면 Android 설정에서 알람 및 리마인더 권한을 허용해 주세요.',
        );
      }
    }

    try {
      await _notifications.zonedSchedule(
        appointmentAlarmNotificationId(appointmentId),
        '약속 출발 시간이에요',
        '“$appointmentTitle” 약속을 위해 지금 출발할 시간이에요.',
        scheduledAt,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            '출발 알림',
            channelDescription: '약속 또는 막차 출발 시각을 알려드려요.',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on PlatformException catch (error) {
      final details = '${error.code} ${error.message ?? ''}'.toLowerCase();
      if (details.contains('exact')) {
        throw const DepartureAlarmException(
          'Android의 정확한 알람 제한으로 약속 알람을 예약하지 못했습니다. 알람 및 리마인더 권한을 확인해 주세요.',
        );
      }
      throw DepartureAlarmException(
        '약속 알람을 예약하지 못했습니다: ${error.message ?? error.code}',
      );
    }
  }

  @override
  Future<void> cancelAppointmentDeparture({
    required String appointmentId,
  }) async {
    _ensureAndroid();
    await _initialize();
    await _notifications.cancel(appointmentAlarmNotificationId(appointmentId));
  }

  @override
  Future<bool> hasAppointmentDeparture({
    required String appointmentId,
  }) async {
    _ensureAndroid();
    await _initialize();
    final notificationId = appointmentAlarmNotificationId(appointmentId);
    final pending = await _notifications.pendingNotificationRequests();
    return pending.any((request) => request.id == notificationId);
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

int appointmentAlarmNotificationId(String appointmentId) {
  final numericId = int.tryParse(appointmentId);
  if (numericId != null &&
      numericId >= 0 &&
      numericId <= 1000000000 &&
      numericId.toString() == appointmentId) {
    return 1100000000 + numericId;
  }

  var hash = 0x811c9dc5;
  for (final codeUnit in appointmentId.codeUnits) {
    hash = ((hash ^ codeUnit) * 0x01000193) & 0x7fffffff;
  }
  return 10000 + (hash % 1000000000);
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
