import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:neujimap_v2/main.dart';
import 'package:neujimap_v2/models.dart';
import 'package:neujimap_v2/schedule_repository.dart';
import 'package:neujimap_v2/schedule_view_model.dart';

class FakeScheduleRepository implements ScheduleRepository {
  List<Appointment> storedAppointments;
  LastTrain? storedLastTrain;
  bool shouldFailFetch;
  bool shouldFailMutation;
  int postCalls = 0;
  int patchCalls = 0;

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

void main() {
  testWidgets('NeujiMapApp renders shared Provider appointment and last-train data',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeScheduleRepository();
    final vm = ScheduleViewModel(repository: repo);

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();

    expect(find.text('늦지맵'), findsOneWidget);
    expect(find.text('강남역 저녁 약속'), findsOneWidget);

    // Switch to Last Train tab sharing the same ScheduleViewModel.
    await tester.tap(find.text('막차 모드'));
    await tester.pumpAndSettle();
    expect(find.text('집 가는 막차 출발까지'), findsOneWidget);
    expect(find.text('강남역 23:41 출발 · 마지막 연결 기준'), findsOneWidget);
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
    expect(find.text('아직 등록된 약속이 없어요'), findsOneWidget);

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

    await tester.pumpWidget(NeujiMapApp(viewModel: vm));
    await tester.pumpAndSettle();

    await tester.tap(find.text('다른 경로 ›'));
    await tester.pumpAndSettle();
    expect(find.text('경로 선택'), findsOneWidget);

    await tester.tap(find.text('이 경로로 출발 알림 받기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(repo.patchCalls, 1);
    expect(vm.chosenRoute?.id, '2');
    expect(find.text('선택한 경로'), findsOneWidget);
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
  });
}
