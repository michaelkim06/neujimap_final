import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:neujimap_v2/screens/home_screen.dart';
import 'package:neujimap_v2/screens/appointment_detail_screen.dart';
import 'package:neujimap_v2/screens/appointment_tab.dart';
import 'package:neujimap_v2/screens/last_train_tab.dart';
import 'package:neujimap_v2/data/appointment_departure_calculator.dart';
import 'package:neujimap_v2/data/appointment_local_settings.dart';
import 'package:neujimap_v2/data/line2_timetable_parser.dart';
import 'package:neujimap_v2/data/line2_timetable_repository.dart';
import 'package:neujimap_v2/data/departure_alarm_service.dart';
import 'package:neujimap_v2/main.dart';
import 'package:neujimap_v2/models.dart';
import 'package:neujimap_v2/screens/route_list.dart';
import 'package:neujimap_v2/schedule_repository.dart';
import 'package:neujimap_v2/schedule_view_model.dart';
import 'package:neujimap_v2/theme.dart';

class FakeScheduleRepository implements ScheduleRepository {
  List<Appointment> storedAppointments;
  LastTrain? storedLastTrain;
  bool shouldFailFetch;
  bool shouldFailMutation;
  int postCalls = 0;
  int patchCalls = 0;
  int deleteCalls = 0;

  FakeScheduleRepository({
    List<Appointment>? appointments,
    LastTrain? lastTrain,
    this.shouldFailFetch = false,
    this.shouldFailMutation = false,
  })  : storedAppointments = appointments ?? [_sampleAppointment()],
        storedLastTrain = lastTrain ?? _sampleLastTrain();

  static Appointment _sampleAppointment() => const Appointment(
        id: '1',
        title: '강남역 저녁 약속',
        arriveDate: '2099-12-31',
        arriveAt: '19:00',
        place: '강남역 11번 출구',
        leaveInMin: 23,
        leaveAt: '18:12',
        etaAt: '18:56',
        slackMin: 4,
        progress: 0.62,
        recommended: RouteSummary(durationMin: 44, transfers: 1, walkMin: 9),
        prep: [
          PrepStep(time: '17:50', label: '준비 시작', done: false),
          PrepStep(time: '18:12', label: '출발', isDeparture: true),
        ],
      );

  static LastTrain _sampleLastTrain() => LastTrain.fromJson({
        'id': '1',
        'leaveInMin': 72,
        'station': '강남역',
        'departAt': '23:41',
        'leaveBy': '23:05',
        'steps': [
          {'label': '강남역 승차', 'time': '23:41', 'tight': false},
        ],
        'fallbacks': [
          {'label': '심야버스', 'detail': '00:30 출발'},
        ],
      });

  @override
  Future<List<Appointment>> fetchAppointments({bool sample = false}) async {
    if (shouldFailFetch) throw Exception('network error');
    return List.of(storedAppointments);
  }

  @override
  Future<Appointment> createAppointment(Appointment appointment) async {
    postCalls++;
    if (shouldFailMutation) throw Exception('post error');
    final created = appointment.copyWith(id: '99');
    storedAppointments = [...storedAppointments, created];
    return created;
  }

  @override
  Future<Appointment> patchAppointment(
    String id,
    Map<String, dynamic> fields,
  ) async {
    patchCalls++;
    if (shouldFailMutation) throw Exception('patch error');
    final idx = storedAppointments.indexWhere((a) => a.id == id);
    final current = storedAppointments[idx];
    final updated = Appointment.fromJson({
      ...current.toJson(),
      ...fields,
    });
    storedAppointments[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteAppointment(String id) async {
    deleteCalls++;
    if (shouldFailMutation) throw Exception('delete error');
    storedAppointments.removeWhere((appointment) => appointment.id == id);
  }

  @override
  Future<List<RouteOption>> fetchRoutes(
    String appointmentId,
    RouteSort sort,
  ) async {
    if (shouldFailFetch) throw Exception('routes error');
    return [
      RouteOption.fromJson({
        'id': '2',
        'durationMin': 47,
        'departAt': '18:13',
        'arriveAt': '19:00',
        'leaveInMin': 24,
        'slackMin': 0,
        'transfers': 2,
        'walkMin': 5,
        'modes': '버스 → 지하철',
        'segments': [
          {'type': 'walk', 'min': 2},
          {'type': 'subway', 'min': 45},
        ],
      }),
    ];
  }

  @override
  Future<LastTrain?> fetchLastTrain() async {
    if (shouldFailFetch) throw Exception('last train error');
    return storedLastTrain;
  }
}

class FakeLine2TimetableRepository implements Line2TimetableRepository {
  final List<Line2TimetableRecord> timetable;
  final Object? error;

  FakeLine2TimetableRepository(this.timetable, {this.error});

  @override
  Future<List<Line2TimetableRecord>> recordsFor(String weekTag) async {
    if (error != null) throw error!;
    return timetable.where((record) => record.weekTag == weekTag).toList();
  }
}

class FakeDepartureAlarmService implements DepartureAlarmService {
  DateTime? scheduledLeaveAt;
  String? originStation;
  String? destinationStation;
  Object? scheduleError;
  Object? cancelError;
  Object? testNotificationError;
  Object? appointmentAlarmScheduleError;
  Object? appointmentAlarmCancelError;
  Object? appointmentAlarmStatusError;
  final Map<String, DateTime> appointmentAlarms = {};
  int scheduleCalls = 0;
  int cancelCalls = 0;
  int testNotificationCalls = 0;
  final List<String> appointmentAlarmScheduleIds = [];
  final List<String> appointmentAlarmCancelIds = [];

  @override
  Future<void> scheduleDeparture({
    required DateTime recommendedLeaveAt,
    required String originStation,
    required String destinationStation,
  }) async {
    scheduleCalls++;
    if (scheduleError != null) throw scheduleError!;
    scheduledLeaveAt = recommendedLeaveAt;
    this.originStation = originStation;
    this.destinationStation = destinationStation;
  }

  @override
  Future<void> cancelDeparture() async {
    cancelCalls++;
    if (cancelError != null) throw cancelError!;
    scheduledLeaveAt = null;
  }

  @override
  Future<void> scheduleTestNotification() async {
    testNotificationCalls++;
    if (testNotificationError != null) throw testNotificationError!;
  }

  @override
  Future<void> scheduleAppointmentDeparture({
    required String appointmentId,
    required String appointmentTitle,
    required DateTime recommendedLeaveAt,
  }) async {
    appointmentAlarmScheduleIds.add(appointmentId);
    if (appointmentAlarmScheduleError != null) {
      throw appointmentAlarmScheduleError!;
    }
    appointmentAlarms[appointmentId] = recommendedLeaveAt;
  }

  @override
  Future<void> cancelAppointmentDeparture({
    required String appointmentId,
  }) async {
    appointmentAlarmCancelIds.add(appointmentId);
    if (appointmentAlarmCancelError != null) {
      throw appointmentAlarmCancelError!;
    }
    appointmentAlarms.remove(appointmentId);
  }

  @override
  Future<bool> hasAppointmentDeparture({
    required String appointmentId,
  }) async {
    if (appointmentAlarmStatusError != null) {
      throw appointmentAlarmStatusError!;
    }
    return appointmentAlarms.containsKey(appointmentId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('appointment alarm notification IDs are stable and appointment-specific',
      () {
    final first = appointmentAlarmNotificationId('appointment-alpha');
    final second = appointmentAlarmNotificationId('appointment-beta');

    expect(appointmentAlarmNotificationId('appointment-alpha'), first);
    expect(first, isNot(second));
    expect(first, isNot(2202));
    expect(first, isNot(2203));
    expect(
      appointmentAlarmNotificationId('123'),
      isNot(appointmentAlarmNotificationId('124')),
    );
  });

  testWidgets('NeujiMapApp renders shared Provider appointment and Line 2 form',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeScheduleRepository();
    final vm = ScheduleViewModel(repository: repo);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();

    expect(find.text('늦지맵'), findsOneWidget);
    expect(find.byKey(const Key('add-appointment-button')), findsOneWidget);
    expect(find.text('다크패턴 비교'), findsNothing);
    expect(find.text('강남역 저녁 약속'), findsOneWidget);
    expect(find.text('출발 정보 입력 필요'), findsNothing);
    expect(find.text('18:12'), findsNothing);
    expect(find.textContaining('44분'), findsNothing);

    // Switch to Last Train tab sharing the same ScheduleViewModel.
    await tester.tap(find.text('막차 모드'));
    for (var i = 0; i < 10 && find.text('2호선 막차 찾기').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('2호선 막차 찾기'), findsOneWidget);
    expect(find.text('집 가는 막차 출발까지'), findsNothing);
    expect(find.textContaining('운행 기준 날짜:'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.text('DAY · 평일 (원본 코드)'), findsNothing);
  });

  testWidgets('appointment departure uses arrival and entered travel minutes',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final arrival = DateTime.now().add(const Duration(hours: 3));
    final arrivalAt = DateTime(
      arrival.year,
      arrival.month,
      arrival.day,
      arrival.hour,
      arrival.minute,
    );
    final appointment = Appointment(
      id: '1',
      title: '시간 계산 약속',
      arriveDate: '${arrivalAt.year.toString().padLeft(4, '0')}-'
          '${arrivalAt.month.toString().padLeft(2, '0')}-'
          '${arrivalAt.day.toString().padLeft(2, '0')}',
      arriveAt: '${arrivalAt.hour.toString().padLeft(2, '0')}:'
          '${arrivalAt.minute.toString().padLeft(2, '0')}',
      place: '약속 장소',
      leaveInMin: 1,
      leaveAt: '18:12',
      etaAt: '19:00',
      slackMin: 1,
      progress: 0.1,
      recommended:
          const RouteSummary(durationMin: 44, transfers: 2, walkMin: 8),
      prep: const [],
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveDepartureSettings(
      const AppointmentDepartureSettings(
        originLabel: '학교',
        expectedTravelMinutes: 30,
        safetyBufferMinutes: 5,
      ),
    );
    final viewModel = ScheduleViewModel(
      repository: FakeScheduleRepository(appointments: [appointment]),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: viewModel));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appointment-row-1')));
    await _pumpDetail(tester);

    expect(find.byKey(const Key('timetable-departure-unavailable')),
        findsOneWidget);
    expect(find.byKey(const Key('manual-departure-fallback')), findsOneWidget);
    expect(find.text('수동 계산'), findsOneWidget);
    expect(
      find.byKey(const Key('timetable-recommended-leave-time')),
      findsNothing,
    );
    final expectedDeparture = arrivalAt.subtract(const Duration(minutes: 35));
    final expectedTime = '${expectedDeparture.hour.toString().padLeft(2, '0')}:'
        '${expectedDeparture.minute.toString().padLeft(2, '0')}';
    final expectedDate = '${expectedDeparture.year.toString().padLeft(4, '0')}-'
        '${expectedDeparture.month.toString().padLeft(2, '0')}-'
        '${expectedDeparture.day.toString().padLeft(2, '0')}';
    expect(find.text(expectedTime), findsOneWidget);
    expect(find.text(expectedDate), findsOneWidget);
    expect(find.text('출발지 표시명: 학교'), findsOneWidget);
    expect(
      find.text('이동 시간은 직접 입력한 값이며 역에서 자동 계산하지 않습니다.'),
      findsOneWidget,
    );
    expect(find.text('이동 30분 + 안전 여유 5분'), findsOneWidget);
    expect(find.byKey(const Key('departure-countdown')), findsOneWidget);
    expect(find.text('18:12'), findsNothing);
    expect(find.textContaining('44분'), findsNothing);
  });

  testWidgets('appointment detail shows a direct timetable recommendation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const appointment = Appointment(
      id: 'timetable-appointment',
      title: '시간표 약속',
      arriveDate: '2026-12-28',
      arriveAt: '11:00',
      place: '약속 장소',
      departureStation: '출발역',
      destinationStation: '도착역',
      leaveInMin: 0,
      leaveAt: '17:00',
      etaAt: '17:30',
      slackMin: 0,
      progress: 0,
      recommended: RouteSummary(durationMin: 30, transfers: 0, walkMin: 0),
      prep: [],
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(
      const SavedHomeProfile(
        '내 집',
        line2StationName: '출발역',
        walkingMinutes: 7,
      ),
    );
    await settingsStore.saveDepartureSettings(
      const AppointmentDepartureSettings(
        expectedTravelMinutes: 30,
        safetyBufferMinutes: 5,
      ),
    );
    final timetable = [
      _line2Record(
        rowNumber: 1,
        stationName: '출발역',
        departureTime: '10:20:00',
      ),
      _line2Record(
        rowNumber: 2,
        stationName: '도착역',
        stt: '10:50:00',
      ),
    ];
    final repository = FakeScheduleRepository(appointments: [appointment]);
    final alarmService = FakeDepartureAlarmService();
    final viewModel = ScheduleViewModel(
      repository: repository,
      line2TimetableRepository: FakeLine2TimetableRepository(timetable),
      appointmentLocalSettingsStore: settingsStore,
      departureAlarmService: alarmService,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: viewModel));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('appointment-row-timetable-appointment')),
    );
    await _pumpDetail(tester);

    expect(find.text('10:08'), findsOneWidget);
    expect(
      find.byKey(const Key('timetable-recommended-leave-time')),
      findsOneWidget,
    );
    expect(
      find.text(
        '열차 2026-12-28 10:20 출발 → 2026-12-28 10:50 도착',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '출발역까지 도보 7분 (내 집 설정) · 승차 전 여유 5분 · 역에서 약속 장소까지 0분',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('manual-departure-fallback')), findsNothing);
    expect(find.byKey(const Key('departure-time-input-summary')), findsNothing);
    expect(
      find.byKey(const Key('edit-appointment-departure-settings')),
      findsOneWidget,
    );
    expect(repository.storedAppointments.single.leaveAt, '17:00');
    expect(repository.patchCalls, 0);

    final appointmentAlarm =
        find.byKey(const Key('appointment-departure-alarm'));
    await tester.ensureVisible(appointmentAlarm);
    expect(tester.widget<CheckboxListTile>(appointmentAlarm).value, isFalse);
    await tester.tap(appointmentAlarm);
    await tester.pumpAndSettle();
    expect(alarmService.appointmentAlarmScheduleIds, ['timetable-appointment']);
    final scheduledAppointmentDeparture =
        alarmService.appointmentAlarms['timetable-appointment']!;
    expect(scheduledAppointmentDeparture.hour, 10);
    expect(scheduledAppointmentDeparture.minute, 8);
    expect(tester.widget<CheckboxListTile>(appointmentAlarm).value, isTrue);
    expect(alarmService.scheduleCalls, 0);

    await tester.tap(appointmentAlarm);
    await tester.pumpAndSettle();
    expect(
      alarmService.appointmentAlarmCancelIds,
      ['timetable-appointment'],
    );
    expect(tester.widget<CheckboxListTile>(appointmentAlarm).value, isFalse);
    expect(alarmService.cancelCalls, 0);

    alarmService.appointmentAlarmScheduleError =
        const DepartureAlarmException('알림 권한이 거부되었습니다.');
    await tester.tap(appointmentAlarm);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(appointmentAlarm).value, isFalse);
    expect(find.text('알림 권한이 거부되었습니다.'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('edit-destination-walking-minutes')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('destination-walking-minutes-field')),
      '20',
    );
    await tester.tap(find.text('저장').last);
    await tester.pumpAndSettle();
    expect(
        await settingsStore.loadDestinationWalkingMinutes(
          'timetable-appointment',
        ),
        20);
    expect(find.text('역→약속 장소 도보 20분 수정'), findsOneWidget);
    expect(find.byKey(const Key('timetable-departure-unavailable')),
        findsOneWidget);
    expect(find.byKey(const Key('manual-departure-fallback')), findsOneWidget);
  });

  testWidgets('appointment detail keeps the past-departure message',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final arrivalAt = DateTime.now().add(const Duration(minutes: 10));
    final appointment = Appointment(
      id: 'past-departure',
      title: '출발 시각이 지난 약속',
      arriveDate: '${arrivalAt.year.toString().padLeft(4, '0')}-'
          '${arrivalAt.month.toString().padLeft(2, '0')}-'
          '${arrivalAt.day.toString().padLeft(2, '0')}',
      arriveAt: '${arrivalAt.hour.toString().padLeft(2, '0')}:'
          '${arrivalAt.minute.toString().padLeft(2, '0')}',
      place: '약속 장소',
      leaveInMin: 0,
      leaveAt: '',
      etaAt: '',
      slackMin: 0,
      progress: 0,
      recommended: const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
      prep: const [],
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveDepartureSettings(
      const AppointmentDepartureSettings(
        expectedTravelMinutes: 30,
        safetyBufferMinutes: 5,
      ),
    );
    final alarmService = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(appointments: [appointment]),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
      departureAlarmService: alarmService,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appointment-row-past-departure')));
    await _pumpDetail(tester);

    expect(find.text('권장 출발 시각이 지났어요.'), findsOneWidget);
    final alarmCheckbox = tester.widget<CheckboxListTile>(find.byKey(
      const Key('appointment-departure-alarm'),
    ));
    expect(alarmCheckbox.onChanged, isNull);
    expect(
      find.text('권장 출발 시각이 지나 알람을 설정할 수 없어요.'),
      findsOneWidget,
    );
  });

  testWidgets('appointment list sorts by arrival and opens the selected detail',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Appointment makeAppointment(
      String id,
      String title,
      String place,
      DateTime arrivalAt,
    ) {
      final date = '${arrivalAt.year.toString().padLeft(4, '0')}-'
          '${arrivalAt.month.toString().padLeft(2, '0')}-'
          '${arrivalAt.day.toString().padLeft(2, '0')}';
      final time = '${arrivalAt.hour.toString().padLeft(2, '0')}:'
          '${arrivalAt.minute.toString().padLeft(2, '0')}';
      return Appointment(
        id: id,
        title: title,
        arriveDate: date,
        arriveAt: time,
        place: place,
        leaveInMin: 0,
        leaveAt: '00:00',
        etaAt: '00:00',
        slackMin: 0,
        progress: 0,
        recommended:
            const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
        prep: const [],
      );
    }

    final now = DateTime.now();
    final soon = makeAppointment(
      'soon',
      '오전 약속',
      '학교',
      now.add(const Duration(hours: 2)),
    );
    final later = makeAppointment(
      'later',
      '저녁 약속',
      '회사',
      now.add(const Duration(hours: 5)),
    );
    final past = makeAppointment(
      'past',
      '지난 약속',
      '집',
      now.subtract(const Duration(hours: 1)),
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveDepartureSettings(
      const AppointmentDepartureSettings(
        expectedTravelMinutes: 30,
        safetyBufferMinutes: 5,
      ),
    );
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(
        appointments: [later, past, soon],
      ),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();

    final soonRow = find.byKey(const Key('appointment-row-soon'));
    final laterRow = find.byKey(const Key('appointment-row-later'));
    expect(soonRow, findsOneWidget);
    expect(laterRow, findsOneWidget);
    expect(find.byKey(const Key('appointment-row-past')), findsNothing);
    expect(
      tester.getTopLeft(soonRow).dy,
      lessThan(tester.getTopLeft(laterRow).dy),
    );

    await tester.ensureVisible(laterRow);
    await tester.tap(laterRow);
    await _pumpDetail(tester);

    expect(find.byKey(const Key('appointment-detail-summary')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('appointment-detail-summary')),
        matching: find.text('저녁 약속'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('appointment-detail-summary')),
        matching: find.text('회사'),
      ),
      findsOneWidget,
    );
    final laterArrival = appointmentArrivalDateTime(later)!;
    final recommendedDeparture =
        laterArrival.subtract(const Duration(minutes: 35));
    expect(
      find.text(
        '${recommendedDeparture.hour.toString().padLeft(2, '0')}:'
        '${recommendedDeparture.minute.toString().padLeft(2, '0')}',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '${recommendedDeparture.year.toString().padLeft(4, '0')}-'
        '${recommendedDeparture.month.toString().padLeft(2, '0')}-'
        '${recommendedDeparture.day.toString().padLeft(2, '0')}',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'appointment detail prefills and persists supported Line 2 stations',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final arrival = DateTime.now().add(const Duration(hours: 4));
    final appointment = Appointment(
      id: 'stations',
      title: '역 선택 약속',
      arriveDate: '${arrival.year.toString().padLeft(4, '0')}-'
          '${arrival.month.toString().padLeft(2, '0')}-'
          '${arrival.day.toString().padLeft(2, '0')}',
      arriveAt: '${arrival.hour.toString().padLeft(2, '0')}:'
          '${arrival.minute.toString().padLeft(2, '0')}',
      place: '약속 장소',
      leaveInMin: 0,
      leaveAt: '',
      etaAt: '',
      slackMin: 0,
      progress: 0,
      recommended: const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
      prep: const [],
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(
      const SavedHomeProfile(
        '가까운 집',
        line2StationName: '출발역',
        walkingMinutes: 14,
      ),
    );
    final repository = FakeScheduleRepository(appointments: [appointment]);
    final vm = ScheduleViewModel(
      repository: repository,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appointment-row-stations')));
    await _pumpDetail(tester);

    final departureField =
        find.byKey(const Key('appointment-departure-station-field-input'));
    final destinationField =
        find.byKey(const Key('appointment-destination-station-field-input'));
    expect(
      tester.widget<TextFormField>(departureField).controller?.text,
      '출발역',
    );
    expect(
      tester.widget<TextFormField>(destinationField).controller?.text,
      isEmpty,
    );

    await tester.enterText(departureField, '');
    await _pumpDetail(tester);
    final homeRecommendation =
        find.byKey(const Key('home-recommended-station-option'));
    final anotherStation =
        find.byKey(const Key('appointment-station-option-도착역'));
    expect(homeRecommendation, findsOneWidget);
    expect(find.text('내 집 추천'), findsOneWidget);
    final recommendationInk = tester.widget<Ink>(
      find.descendant(
        of: homeRecommendation,
        matching: find.byType(Ink),
      ),
    );
    expect(
      (recommendationInk.decoration! as BoxDecoration).color,
      const Color(0xFFFFF8E1),
    );
    expect(
      tester.getTopLeft(homeRecommendation).dy,
      lessThan(tester.getTopLeft(anotherStation).dy),
    );

    await tester.enterText(departureField, '도착');
    await _pumpDetail(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.data == '도착역',
      ),
    );
    await _pumpDetail(tester);

    await tester.enterText(destinationField, '출발');
    await _pumpDetail(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.data == '출발역',
      ),
    );
    await _pumpDetail(tester);

    final saveStations = find.byKey(const Key('save-appointment-stations'));
    await tester.ensureVisible(saveStations);
    await tester.tap(saveStations);
    await _pumpDetail(tester);

    expect(repository.patchCalls, 1);
    expect(repository.storedAppointments.single.departureStation, '도착역');
    expect(repository.storedAppointments.single.destinationStation, '출발역');
    expect(vm.appointments.single.departureStation, '도착역');
    expect(vm.appointments.single.destinationStation, '출발역');
  });

  testWidgets('appointment detail does not infer a station from home address',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final arrival = DateTime.now().add(const Duration(hours: 4));
    final appointment = Appointment(
      id: 'no-home-station',
      title: '역 미선택 약속',
      arriveDate: '${arrival.year.toString().padLeft(4, '0')}-'
          '${arrival.month.toString().padLeft(2, '0')}-'
          '${arrival.day.toString().padLeft(2, '0')}',
      arriveAt: '${arrival.hour.toString().padLeft(2, '0')}:'
          '${arrival.minute.toString().padLeft(2, '0')}',
      place: '주소',
      leaveInMin: 0,
      leaveAt: '',
      etaAt: '',
      slackMin: 0,
      progress: 0,
      recommended: const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
      prep: const [],
    );
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(
      const SavedHomeProfile(
        '외곽 아파트 주소',
        line2StationName: '지원하지 않는 역',
        walkingMinutes: 20,
      ),
    );
    final alarmService = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(appointments: [appointment]),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
      departureAlarmService: alarmService,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appointment-row-no-home-station')));
    await _pumpDetail(tester);

    final departureField = tester.widget<TextFormField>(
      find.byKey(const Key('appointment-departure-station-field-input')),
    );
    expect(departureField.controller?.text, isEmpty);
    expect(find.text('내 집 추천'), findsNothing);
    expect(find.text('출발 정보 입력 필요'), findsOneWidget);
    final alarmCheckbox = tester.widget<CheckboxListTile>(find.byKey(
      const Key('appointment-departure-alarm'),
    ));
    expect(alarmCheckbox.onChanged, isNull);
    expect(
      find.text('권장 출발 시각을 계산할 수 없어 알람을 설정할 수 없어요.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'appointment list home chip registers a home and opens its editor',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('saved-home-register-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('saved-home-register-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('saved-home-name-field')),
      '우리 아파트',
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(vm.savedHome?.label, '우리 아파트');
    final homeChip = find.byKey(const Key('saved-home-edit-button'));
    expect(
      find.descendant(of: homeChip, matching: find.text('내 집 수정')),
      findsOneWidget,
    );
    await tester.tap(homeChip);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const Key('saved-home-name-field')),
          )
          .controller
          ?.text,
      '우리 아파트',
    );
  });

  testWidgets('appointment list home chip does not expand into a home card',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(
      const SavedHomeProfile(
        '우리 집',
        line2StationName: '출발역',
        walkingMinutes: 12,
      ),
    );
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('saved-home-chip')), findsOneWidget);
    expect(find.text('우리 집'), findsNothing);
    expect(find.text('출발역 · 도보 12분'), findsNothing);
    final homeChip = find.byKey(const Key('saved-home-edit-button'));
    expect(homeChip, findsOneWidget);
    expect(tester.getTopLeft(homeChip).dx, lessThan(32));
  });

  testWidgets(
      'appointment deletion persists and returns to the list on success',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = FakeScheduleRepository(
      appointments: [
        FakeScheduleRepository._sampleAppointment().copyWith(prep: const []),
      ],
    );
    final viewModel = ScheduleViewModel(
      repository: repository,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_appointmentDeletionTestApp(viewModel));
    await tester.pumpAndSettle();
    final appointmentRow = find.byKey(const Key('appointment-row-1'));
    await tester.ensureVisible(appointmentRow);
    await tester.tap(appointmentRow);
    await _pumpDetail(tester);
    expect(find.byKey(const Key('appointment-detail-summary')), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('appointment-detail-summary')),
      const Offset(0, -800),
    );
    await tester.pumpAndSettle();
    final deleteButton = find.byKey(const Key('delete-appointment-button'));
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('confirm-delete-appointment')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirm-delete-appointment')));
    await tester.pumpAndSettle();

    expect(repository.deleteCalls, 1);
    expect(repository.storedAppointments, isEmpty);
    expect(viewModel.appointments, isEmpty);
    expect(find.byKey(const Key('appointment-detail-summary')), findsNothing);
    expect(find.byKey(const Key('no-upcoming-appointments')), findsOneWidget);
  });

  testWidgets('appointment deletion failure keeps detail and reports error',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = FakeScheduleRepository(
      appointments: [
        FakeScheduleRepository._sampleAppointment().copyWith(prep: const []),
      ],
      shouldFailMutation: true,
    );
    final viewModel = ScheduleViewModel(
      repository: repository,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_appointmentDeletionTestApp(viewModel));
    await tester.pumpAndSettle();
    final appointmentRow = find.byKey(const Key('appointment-row-1'));
    await tester.ensureVisible(appointmentRow);
    await tester.tap(appointmentRow);
    await _pumpDetail(tester);
    expect(find.text('약속 상세'), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('appointment-detail-summary')),
      const Offset(0, -800),
    );
    await tester.pumpAndSettle();
    final deleteButton = find.byKey(const Key('delete-appointment-button'));
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-appointment')));
    await tester.pumpAndSettle();

    expect(repository.deleteCalls, 1);
    expect(repository.storedAppointments, hasLength(1));
    expect(viewModel.appointments, hasLength(1));
    expect(find.text('약속 상세'), findsOneWidget);
    expect(find.byKey(const Key('delete-appointment-error')), findsOneWidget);
    expect(
      find.text('약속을 삭제하지 못했어요. 다시 시도해 주세요.'),
      findsOneWidget,
    );
  });

  testWidgets('appointment form validates required fields', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeScheduleRepository();
    await tester.pumpWidget(
      NeujiMapApp(viewModel: ScheduleViewModel(repository: repo)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('약속 추가'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(find.text('약속 제목을 입력해 주세요.'), findsOneWidget);
    expect(find.text('약속 장소를 입력해 주세요.'), findsOneWidget);
    expect(find.text('약속 날짜를 선택해 주세요.'), findsOneWidget);
    expect(find.text('도착 시각을 선택해 주세요.'), findsOneWidget);
    expect(repo.postCalls, 0);
  });

  testWidgets('appointment form posts and displays entered values',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeScheduleRepository();
    final vm = ScheduleViewModel(repository: repo);
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('약속 추가'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(const Key('appointment-title')), '캡스톤 발표');
    await tester.enterText(
        find.byKey(const Key('appointment-place')), '공학관 301호');
    await tester.tap(find.byKey(const Key('appointment-date-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appointment-time-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(repo.postCalls, 1);
    expect(vm.appointments.first.title, '캡스톤 발표');
    expect(vm.appointments.first.place, '공학관 301호');
    expect(vm.appointments.first.arriveDate, isNotNull);
    expect(vm.appointments.first.arriveAt, matches(RegExp(r'^\d{2}:\d{2}$')));
    expect(
      find.descendant(
        of: find.byKey(const Key('appointment-row-99')),
        matching: find.text('캡스톤 발표'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('일정을 저장했어요'), findsOneWidget);
  });

  testWidgets('dark-pattern demo exit cancels a pending repeat without alarms',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      departureAlarmService: service,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _calculateLine2Recommendation(tester);

    await tester.tap(find.byKey(const Key('dark-pattern-button-dark')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dark-pattern-request')), findsOneWidget);
    expect(find.text('알람 설정'), findsNWidgets(2));
    expect(find.text('괜찮아요'), findsOneWidget);
    expect(find.text('체험 종료'), findsOneWidget);
    final refusalButton = find.byKey(const Key('simulated-refusal-button'));
    await tester.tap(find.byKey(const Key('simulated-alarm-button')));
    await tester.pumpAndSettle();
    expect(
      find.text('교육용 시뮬레이션입니다. 실제 알람은 설정되지 않았어요.'),
      findsOneWidget,
    );
    expect(service.scheduleCalls, 0);
    expect(service.cancelCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(tester.takeException(), isNull);

    await tester.tap(refusalButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsNothing);
    final endExperience = find.text('체험 종료');
    expect(endExperience, findsOneWidget);
    await tester.tap(endExperience);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsNothing);

    expect(service.scheduleCalls, 0);
    expect(service.cancelCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark-pattern demo stops after three refusals',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      departureAlarmService: service,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _calculateLine2Recommendation(tester);

    final refusalButton = find.byKey(const Key('simulated-refusal-button'));
    await tester.tap(find.byKey(const Key('dark-pattern-button-dark')));
    await tester.pumpAndSettle();
    await tester.tap(refusalButton);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsOneWidget);

    await tester.tap(refusalButton);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsOneWidget);

    await tester.tap(refusalButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsNothing);

    expect(service.scheduleCalls, 0);
    expect(service.cancelCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('honest dark-pattern demo remains closed after refusal',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      departureAlarmService: service,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _calculateLine2Recommendation(tester);

    await tester.tap(find.byKey(const Key('dark-pattern-button-honest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('simulated-refusal-button')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dark-pattern-request')), findsNothing);
    expect(service.scheduleCalls, 0);
    expect(service.cancelCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide mode transitions respect reduced-motion settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      _reducedMotionHomeApp(vm),
    );
    await tester.pumpAndSettle();

    final switchers =
        tester.widgetList<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
    expect(switchers.any((switcher) => switcher.duration == Duration.zero),
        isTrue);
    await _calculateLine2Recommendation(tester, wide: true);
    expect(find.text('다크패턴 체험 (×)'), findsOneWidget);
    expect(find.text('정직한 버전 체험 (○)'), findsOneWidget);
    expect(find.text('교육용 시뮬레이션'), findsNothing);
    expect(find.text('다크패턴 비교'), findsNothing);
  });

  testWidgets('phone tabs disable swiping with reduced motion',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final vm = ScheduleViewModel(repository: FakeScheduleRepository());
    addTearDown(vm.dispose);
    await tester.pumpWidget(_reducedMotionHomeApp(vm));
    await tester.pumpAndSettle();

    final tabView = tester.widget<TabBarView>(find.byType(TabBarView));
    expect(tabView.physics, isA<NeverScrollableScrollPhysics>());
  });

  testWidgets('Line 2 form displays a destination-verified recommendation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    final serviceStart = DateTime.utc(now.year, now.month, now.day);
    final departure = DateTime.utc(
      serviceStart.year,
      serviceStart.month,
      serviceStart.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 60));
    final arrival = departure.add(const Duration(minutes: 8));
    final timetable = [
      _line2Record(
        rowNumber: 1,
        stationName: '출발역',
        departureTime: _serviceTime(serviceStart, departure),
      ),
      _line2Record(
        rowNumber: 2,
        stationName: '도착역',
        stt: _serviceTime(serviceStart, arrival),
      ),
    ];
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository: FakeLine2TimetableRepository(timetable),
    );

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);

    await _chooseStation(tester, '출발역');
    await _chooseStation(tester, '도착역');
    await tester.ensureVisible(find.text('막차 확인'));
    await tester.tap(find.text('막차 확인'));
    await tester.pumpAndSettle();

    expect(find.text('목적지까지 확인된 막차'), findsOneWidget);
    expect(find.textContaining('열차 9876'), findsOneWidget);
  });

  testWidgets('saved home station and walking time prefill Line 2 inputs',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(
      const SavedHomeProfile(
        '아파트 101동',
        line2StationName: '출발역',
        walkingMinutes: 16,
      ),
    );
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);
    await tester.pumpAndSettle();

    final originField = tester.widget<TextField>(
      find.byKey(const ValueKey('line2-origin-station-DAY-field')),
    );
    final walkingField = tester.widget<TextFormField>(
      find.byKey(const Key('line2-walking-minutes-field')),
    );
    expect(originField.controller?.text, '출발역');
    expect(walkingField.controller?.text, '16');
  });

  test('saved home profile stores an optional selected station locally',
      () async {
    final repo = FakeScheduleRepository();
    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    final vm = ScheduleViewModel(
      repository: repo,
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await vm.appointmentLocalSettingsReady;
    await vm.saveHomeProfile(
      const SavedHomeProfile(
        '우리 아파트 101동',
        line2StationName: '출발역',
        walkingMinutes: 12,
      ),
    );

    expect(vm.savedHome?.label, '우리 아파트 101동');
    expect(vm.savedHome?.line2StationName, '출발역');
    expect(vm.savedHome?.walkingMinutes, 12);
    expect(repo.postCalls, 0);
    expect((await settingsStore.loadSavedHome())?.line2StationName, '출발역');
  });

  testWidgets('saved home without a Line 2 station does not infer a station',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settingsStore = SharedPreferencesAppointmentSettingsStore();
    await settingsStore.saveSavedHome(const SavedHomeProfile('회사 주소'));
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
      appointmentLocalSettingsStore: settingsStore,
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);
    await tester.pumpAndSettle();

    final originField = tester.widget<TextField>(
      find.byKey(const ValueKey('line2-origin-station-DAY-field')),
    );
    final walkingField = tester.widget<TextFormField>(
      find.byKey(const Key('line2-walking-minutes-field')),
    );
    expect(originField.controller?.text, isEmpty);
    expect(walkingField.controller?.text, '10');
  });

  testWidgets(
      'Last Train alarm schedules and cancels the recommended leave time',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = FakeDepartureAlarmService();
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    final serviceStart = DateTime.utc(now.year, now.month, now.day);
    final departure = DateTime.utc(
      serviceStart.year,
      serviceStart.month,
      serviceStart.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 60));
    final arrival = departure.add(const Duration(minutes: 8));
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      departureAlarmService: service,
      line2TimetableRepository: FakeLine2TimetableRepository([
        _line2Record(
          rowNumber: 1,
          stationName: '출발역',
          departureTime: _serviceTime(serviceStart, departure),
        ),
        _line2Record(
          rowNumber: 2,
          stationName: '도착역',
          stt: _serviceTime(serviceStart, arrival),
        ),
      ]),
    );

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);
    await _chooseStation(tester, '출발역');
    await _chooseStation(tester, '도착역');
    await tester.ensureVisible(find.text('막차 확인'));
    await tester.tap(find.text('막차 확인'));
    await tester.pumpAndSettle();

    final checkbox = find.byType(Checkbox);
    await tester.ensureVisible(checkbox);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    expect(vm.lastTrainAlarmOn, isTrue);
    expect(service.scheduleCalls, 1);
    expect(service.scheduledLeaveAt,
        departure.subtract(const Duration(minutes: 15)));
    expect(service.originStation, '출발역');
    expect(service.destinationStation, '도착역');
    expect(find.text('권장 출발 시각에 알람을 설정했습니다.'), findsOneWidget);

    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    expect(vm.lastTrainAlarmOn, isFalse);
    expect(service.cancelCalls, 1);
    expect(service.scheduledLeaveAt, isNull);
    expect(find.text('출발 알람을 취소했습니다.'), findsOneWidget);

    service.scheduleError = const DepartureAlarmException('알림 권한이 거부되었습니다.');
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    expect(vm.lastTrainAlarmOn, isFalse);
    expect(find.text('알림 권한이 거부되었습니다.'), findsOneWidget);
  });

  testWidgets(
      'debug test notification schedules independently and reports failures',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final service = FakeDepartureAlarmService();
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      departureAlarmService: service,
      line2TimetableRepository:
          FakeLine2TimetableRepository(_line2TestRecords()),
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ScheduleViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: Scaffold(
            body: LastTrainTab(
              honestVersionSelected: false,
              honestPromptDismissed: false,
              onVersionChanged: (_) {},
              onDismissHonestPrompt: () {},
              testNotificationService: service,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _chooseStation(tester, '출발역');
    await _chooseStation(tester, '도착역');
    await tester.ensureVisible(find.text('막차 확인'));
    await tester.tap(find.text('막차 확인'));
    await tester.pumpAndSettle();

    final testButton = find.byKey(const Key('test-notification-button'));
    await tester.ensureVisible(testButton);
    expect(testButton, findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await tester.tap(testButton);
    await tester.pumpAndSettle();

    expect(service.testNotificationCalls, 1);
    expect(service.scheduleCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(
      find.text(
        '테스트 알림을 10초 후 예약했습니다. 실제 출발 알람과는 별도입니다.',
      ),
      findsOneWidget,
    );

    service.testNotificationError = const DepartureAlarmException(
      '정확한 알람 권한이 거부되었습니다.',
    );
    await tester.tap(testButton);
    await tester.pumpAndSettle();

    expect(service.testNotificationCalls, 2);
    expect(service.scheduleCalls, 0);
    expect(vm.lastTrainAlarmOn, isFalse);
    expect(
      find.text('테스트 알림 실패: 정확한 알람 권한이 거부되었습니다.'),
      findsOneWidget,
    );
  });

  test('last-train voice response handles due and elapsed times', () {
    final now = DateTime.utc(2026, 12, 23, 18);

    expect(
      buildLastTrainVoiceResponse(
        trainDepartureAt: now.add(const Duration(minutes: 25)),
        recommendedLeaveAt: now.add(const Duration(minutes: 10)),
        now: now,
      ),
      '막차까지 25분 남았어요. 10분 안에 출발하세요.',
    );
    expect(
      buildLastTrainVoiceResponse(
        trainDepartureAt: now.add(const Duration(minutes: 25)),
        recommendedLeaveAt: now.subtract(const Duration(seconds: 1)),
        now: now,
      ),
      '막차까지 25분 남았어요. 권장 출발 시각이 지났으니 지금 바로 출발하세요.',
    );
    expect(
      buildLastTrainVoiceResponse(
        trainDepartureAt: now.subtract(const Duration(seconds: 1)),
        recommendedLeaveAt: now.subtract(const Duration(minutes: 16)),
        now: now,
      ),
      '막차 출발 시각이 지났어요. 다음 운행 시간표를 확인해 주세요.',
    );
  });

  testWidgets('last-train voice button speaks and displays actual time context',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    final serviceStart = DateTime.utc(now.year, now.month, now.day);
    final departure = DateTime.utc(
      serviceStart.year,
      serviceStart.month,
      serviceStart.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 61));
    final arrival = departure.add(const Duration(minutes: 8));
    final spokenMessages = <String>[];
    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository: FakeLine2TimetableRepository([
        _line2Record(
          rowNumber: 1,
          stationName: '출발역',
          departureTime: _serviceTime(serviceStart, departure),
        ),
        _line2Record(
          rowNumber: 2,
          stationName: '도착역',
          stt: _serviceTime(serviceStart, arrival),
        ),
      ]),
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ScheduleViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: Scaffold(
            body: LastTrainTab(
              honestVersionSelected: false,
              honestPromptDismissed: false,
              onVersionChanged: (_) {},
              onDismissHonestPrompt: () {},
              voiceSpeaker: (message) async {
                spokenMessages.add(message);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _chooseStation(tester, '출발역');
    await _chooseStation(tester, '도착역');
    await tester.ensureVisible(find.text('막차 확인'));
    await tester.tap(find.text('막차 확인'));
    await tester.pumpAndSettle();

    final voiceButton = find.byKey(const Key('ask-last-train-voice-button'));
    await tester.ensureVisible(voiceButton);
    expect(find.byKey(const Key('last-train-voice-response')), findsNothing);
    expect(spokenMessages, isEmpty);
    final response = buildLastTrainVoiceResponse(
      trainDepartureAt: departure,
      recommendedLeaveAt: departure.subtract(const Duration(minutes: 15)),
      now: DateTime.now().toUtc().add(const Duration(hours: 9)),
    );
    await tester.tap(voiceButton);
    await tester.pumpAndSettle();

    expect(find.text(response), findsOneWidget);
    expect(find.byKey(const Key('last-train-voice-response')), findsOneWidget);
    expect(spokenMessages, [response]);
  });

  testWidgets('Line 2 form reports missing local timetable data',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository: FakeLine2TimetableRepository(
        const [],
        error: StateError('missing asset'),
      ),
    );
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);
    await tester.pumpAndSettle();

    expect(find.text('Line 2 시간표를 불러오지 못했습니다.'), findsOneWidget);
    expect(find.textContaining('missing asset'), findsOneWidget);
  });

  testWidgets('Line 2 form validates walking time before calculation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final vm = ScheduleViewModel(
      repository: FakeScheduleRepository(),
      line2TimetableRepository: FakeLine2TimetableRepository(const []),
    );
    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();
    await _openLastTrainTab(tester);
    await tester.pumpAndSettle();

    final walkingField = find.descendant(
      of: find.byType(Form),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(walkingField, '');
    await tester.ensureVisible(find.text('막차 확인'));
    await tester.tap(find.text('막차 확인'));
    await tester.pumpAndSettle();

    expect(find.text('걷는 시간을 입력해 주세요.'), findsOneWidget);
  });

  testWidgets('Empty and error states render properly from ScheduleViewModel',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final emptyVm = ScheduleViewModel(
      repository: FakeScheduleRepository(appointments: const []),
    );
    await tester.pumpWidget(NeujiMapApp(viewModel: emptyVm));
    await tester.pumpAndSettle();
    expect(find.text('예정된 약속이 없어요'), findsOneWidget);

    final errVm = ScheduleViewModel(
      repository: FakeScheduleRepository(shouldFailFetch: true),
    );
    await tester.pumpWidget(NeujiMapApp(viewModel: errVm));
    await tester.pumpAndSettle();
    expect(find.text('약속 정보를 불러오지 못했어요'), findsOneWidget);
  });

  testWidgets('RouteListScreen updates shared ScheduleViewModel via PATCH',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeScheduleRepository();
    final vm = ScheduleViewModel(repository: repo);

    await tester.pumpWidget(
      ChangeNotifierProvider<ScheduleViewModel>.value(
        value: vm,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  key: const Key('open-demo-route'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RouteListScreen(
                          appointment: repo.storedAppointments.single,
                        ),
                      ),
                    );
                  },
                  child: const Text('데모 경로 열기'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-demo-route')));
    await tester.pumpAndSettle();
    expect(find.text('경로 선택'), findsOneWidget);
    expect(
      find.text(
        '데모 경로입니다. 선택한 출발지와 무관하며 실제 이동 시간으로 사용할 수 없습니다.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('집 →'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Hero && widget.tag == neujimapBrandHeroTag,
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('이 경로로 출발 알림 받기'));
    await tester.tap(find.text('이 경로로 출발 알림 받기'));
    await _pumpDetail(tester);
    await tester.tap(find.text('확인'));
    await _pumpDetail(tester);

    expect(repo.patchCalls, 1);
    expect(vm.chosenRoute?.id, '2');
    expect(find.text('예시 자료이며 출발 시각 계산에 사용되지 않습니다.'), findsNothing);
    expect(find.text('47분 · 환승 2회 · 도보 5분'), findsNothing);
  });

  test('ScheduleViewModel POST createSchedule and PATCH togglePrepStep',
      () async {
    final repo = FakeScheduleRepository();
    final vm = ScheduleViewModel(repository: repo);

    final initial = await vm.appointmentsFuture;
    expect(initial.length, 1);

    final created = await vm.createSchedule(
      const Appointment(
        id: '',
        title: '새 약속',
        arriveAt: '20:00',
        place: '홍대입구역',
        leaveInMin: 30,
        leaveAt: '19:20',
        etaAt: '19:55',
        slackMin: 5,
        progress: 0.5,
        recommended: RouteSummary(durationMin: 35, transfers: 0, walkMin: 5),
        prep: [PrepStep(time: '19:00', label: '준비 시작')],
      ),
    );
    expect(created?.id, '99');
    expect(repo.postCalls, 1);
    expect(vm.appointments.length, 2);

    final ok = await vm.togglePrepStep(vm.appointments.first, 0, true);
    expect(ok, isTrue);
    expect(repo.patchCalls, 1);
    expect(vm.appointments.first.prep.first.done, isTrue);
  });

  test('Models parse string IDs returned by json-server v1', () {
    final appt = Appointment.fromJson({
      'id': '1',
      'title': '강남역 저녁 약속',
      'arriveAt': '19:00',
      'place': '강남역 11번 출구',
      'departureStation': '서울대입구',
      'destinationStation': '성수',
      'leaveInMin': 23,
      'leaveAt': '18:12',
      'etaAt': '18:56',
      'slackMin': 4,
      'progress': 0.62,
      'recommended': {'durationMin': 44, 'transfers': 1, 'walkMin': 9},
      'prep': [
        {'time': '17:50', 'label': '준비 시작', 'done': true, 'isDeparture': false},
      ],
    });
    expect(appt.id, '1');
    expect(appt.toCreateJson().containsKey('id'), isFalse);
    expect(appt.toJson()['departureStation'], '서울대입구');
    expect(appt.toJson()['destinationStation'], '성수');
  });
}

Future<void> _chooseStation(WidgetTester tester, String station) async {
  final field = find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == (station == '출발역' ? '출발역' : '도착역'),
  );
  await tester.enterText(field, station);
  await tester.pumpAndSettle();
  await tester.tap(find.text(station).last);
  await tester.pumpAndSettle();
}

Future<void> _pumpDetail(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump();
}

Widget _appointmentDeletionTestApp(ScheduleViewModel viewModel) {
  return ChangeNotifierProvider.value(
    value: viewModel,
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: AppointmentTab(
            onAddAppointment: () {},
            onOpenAppointment: (appointment) {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => AppointmentDetailScreen(
                    appointment: appointment,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

Future<void> _openLastTrainTab(WidgetTester tester) async {
  await tester.tap(find.text('막차 모드'));
  await tester.pumpAndSettle();
}

Future<void> _calculateLine2Recommendation(
  WidgetTester tester, {
  bool wide = false,
}) async {
  if (wide) {
    await tester.tap(find.text('막차').last);
  } else {
    await _openLastTrainTab(tester);
  }
  await tester.pumpAndSettle();
  await _chooseStation(tester, '출발역');
  await _chooseStation(tester, '도착역');
  await tester.ensureVisible(find.text('막차 확인'));
  await tester.tap(find.text('막차 확인'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('목적지까지 확인된 막차'));
  await tester.pumpAndSettle();
  final recommendationCard = find.text('목적지까지 확인된 막차');
  final resultListView = find
      .ancestor(of: recommendationCard, matching: find.byType(ListView))
      .first;
  final resultScrollable = find
      .descendant(of: resultListView, matching: find.byType(Scrollable))
      .first;
  await tester.scrollUntilVisible(
    find.byKey(const Key('dark-pattern-button-dark')),
    200,
    scrollable: resultScrollable,
  );
  await tester.pumpAndSettle();
}

Widget _reducedMotionHomeApp(ScheduleViewModel vm) {
  return ChangeNotifierProvider<ScheduleViewModel>.value(
    value: vm,
    child: MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: const HomeScreen(),
        ),
      ),
    ),
  );
}

Line2TimetableRecord _line2Record({
  required int rowNumber,
  required String stationName,
  String stt = '',
  String departureTime = '',
}) =>
    Line2TimetableRecord(
      rowNumber: rowNumber,
      lineCode: '2',
      stationCode: '$rowNumber',
      stationName: stationName,
      weekTag: 'DAY',
      directionTag: 'IN',
      branchCode: '',
      trainNumber: '9876',
      stt: stt,
      departureTime: departureTime,
      startStationName: '출발역',
      destinationStationName: '도착역',
    );

String _serviceTime(DateTime serviceStart, DateTime time) {
  final offset = time.difference(serviceStart);
  final hours = offset.inHours.toString().padLeft(2, '0');
  final minutes = (offset.inMinutes % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:00';
}

List<Line2TimetableRecord> _line2TestRecords() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 9));
  final serviceStart = DateTime.utc(now.year, now.month, now.day);
  final departure = DateTime.utc(
    serviceStart.year,
    serviceStart.month,
    serviceStart.day,
    now.hour,
    now.minute,
  ).add(const Duration(minutes: 60));
  final arrival = departure.add(const Duration(minutes: 8));
  return [
    _line2Record(
      rowNumber: 1,
      stationName: '출발역',
      departureTime: _serviceTime(serviceStart, departure),
    ),
    _line2Record(
      rowNumber: 2,
      stationName: '도착역',
      stt: _serviceTime(serviceStart, arrival),
    ),
  ];
}
