import 'dart:async';

import 'package:flutter/foundation.dart';

import 'data/appointment_local_settings.dart';
import 'data/departure_alarm_service.dart';
import 'data/line2_last_train_calculator.dart';
import 'data/line2_timetable_parser.dart';
import 'data/line2_timetable_repository.dart';
import 'models.dart';
import 'schedule_repository.dart';

/// 여러 화면(홈 · 약속 · 경로 선택 · 막차)이 공유하는 일정 상태 ViewModel
class ScheduleViewModel extends ChangeNotifier {
  final ScheduleRepository _repo;
  final Line2TimetableRepository _line2TimetableRepository;
  final DepartureAlarmService _departureAlarmService;
  final AppointmentLocalSettingsStore _appointmentLocalSettingsStore;

  ScheduleViewModel({
    ScheduleRepository? repository,
    Line2TimetableRepository? line2TimetableRepository,
    DepartureAlarmService? departureAlarmService,
    AppointmentLocalSettingsStore? appointmentLocalSettingsStore,
  })  : _repo = repository ?? const HttpScheduleRepository(),
        _line2TimetableRepository =
            line2TimetableRepository ?? AssetLine2TimetableRepository(),
        _departureAlarmService =
            departureAlarmService ?? AndroidLocalDepartureAlarmService(),
        _appointmentLocalSettingsStore = appointmentLocalSettingsStore ??
            SharedPreferencesAppointmentSettingsStore() {
    _appointmentsFuture = _track(_loadAppointments(sample: false));
    _lastTrainFuture = _track(_repo.fetchLastTrain());
    unawaited(loadAppointmentLocalSettings());
  }

  /// FutureBuilder가 아직 붙지 않았거나 다른 탭에 있을 때 미처리 예외가 터지지 않게 표시만 한다.
  Future<T> _track<T>(Future<T> future) {
    future.then<void>((_) {}, onError: (_) {});
    return future;
  }

  String _originLabel = '집';
  Address? _originAddress;
  RouteOption? _chosenRoute;
  bool _sample = false;
  bool _isSaving = false;
  bool _appointmentLocalSettingsLoading = true;
  bool _appointmentLocalSettingsSaving = false;
  bool _lastTrainAlarmOn = false;
  String? _mutationError;
  Object? _appointmentLocalSettingsError;
  SavedHomeProfile? _savedHome;
  AppointmentDepartureSettings _appointmentDepartureSettings =
      const AppointmentDepartureSettings();
  List<Appointment> _appointments = [];

  late Future<List<Appointment>> _appointmentsFuture;
  late Future<LastTrain?> _lastTrainFuture;
  late Future<void> _appointmentLocalSettingsReady;

  String get originLabel => _originLabel;
  Address? get originAddress => _originAddress;
  RouteOption? get chosenRoute => _chosenRoute;
  bool get isSample => _sample;
  bool get isSaving => _isSaving;
  bool get appointmentLocalSettingsLoading => _appointmentLocalSettingsLoading;
  bool get appointmentLocalSettingsSaving => _appointmentLocalSettingsSaving;
  bool get lastTrainAlarmOn => _lastTrainAlarmOn;
  String? get mutationError => _mutationError;
  Object? get appointmentLocalSettingsError => _appointmentLocalSettingsError;
  SavedHomeProfile? get savedHome => _savedHome;
  AppointmentDepartureSettings get appointmentDepartureSettings =>
      _appointmentDepartureSettings;
  List<Appointment> get appointments => List.unmodifiable(_appointments);

  Future<List<Appointment>> get appointmentsFuture => _appointmentsFuture;
  Future<LastTrain?> get lastTrainFuture => _lastTrainFuture;
  Future<void> get appointmentLocalSettingsReady =>
      _appointmentLocalSettingsReady;

  Future<void> loadAppointmentLocalSettings() {
    final operation = _loadAppointmentLocalSettings();
    _appointmentLocalSettingsReady = operation;
    return operation;
  }

  Future<void> _loadAppointmentLocalSettings() async {
    _appointmentLocalSettingsLoading = true;
    _appointmentLocalSettingsError = null;
    notifyListeners();
    try {
      final savedHome = await _appointmentLocalSettingsStore.loadSavedHome();
      final departureSettings =
          await _appointmentLocalSettingsStore.loadDepartureSettings();
      _savedHome = savedHome;
      _appointmentDepartureSettings = departureSettings;
    } catch (error) {
      _appointmentLocalSettingsError = error;
    } finally {
      _appointmentLocalSettingsLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveAppointmentDepartureSettings(
    AppointmentDepartureSettings settings,
  ) async {
    _appointmentLocalSettingsSaving = true;
    _appointmentLocalSettingsError = null;
    notifyListeners();
    try {
      await _appointmentLocalSettingsStore.saveDepartureSettings(settings);
      _appointmentDepartureSettings = settings;
    } catch (error) {
      _appointmentLocalSettingsError = error;
      rethrow;
    } finally {
      _appointmentLocalSettingsSaving = false;
      notifyListeners();
    }
  }

  Future<void> saveHomeProfile(SavedHomeProfile home) async {
    _appointmentLocalSettingsSaving = true;
    _appointmentLocalSettingsError = null;
    notifyListeners();
    try {
      final previousHome = _savedHome;
      await _appointmentLocalSettingsStore.saveSavedHome(home);
      _savedHome = home;
      if (previousHome != null &&
          _appointmentDepartureSettings.originLabel == previousHome.label) {
        final updatedSettings = AppointmentDepartureSettings(
          originLabel: home.label,
          expectedTravelMinutes:
              _appointmentDepartureSettings.expectedTravelMinutes,
          safetyBufferMinutes:
              _appointmentDepartureSettings.safetyBufferMinutes,
        );
        await _appointmentLocalSettingsStore
            .saveDepartureSettings(updatedSettings);
        _appointmentDepartureSettings = updatedSettings;
      }
    } catch (error) {
      _appointmentLocalSettingsError = error;
      rethrow;
    } finally {
      _appointmentLocalSettingsSaving = false;
      notifyListeners();
    }
  }

  Future<void> deleteSavedHome() async {
    _appointmentLocalSettingsSaving = true;
    _appointmentLocalSettingsError = null;
    notifyListeners();
    try {
      final deletedHome = _savedHome;
      await _appointmentLocalSettingsStore.deleteSavedHome();
      _savedHome = null;
      if (deletedHome != null &&
          _appointmentDepartureSettings.originLabel == deletedHome.label) {
        final updatedSettings = AppointmentDepartureSettings(
          expectedTravelMinutes:
              _appointmentDepartureSettings.expectedTravelMinutes,
          safetyBufferMinutes:
              _appointmentDepartureSettings.safetyBufferMinutes,
        );
        await _appointmentLocalSettingsStore
            .saveDepartureSettings(updatedSettings);
        _appointmentDepartureSettings = updatedSettings;
      }
    } catch (error) {
      _appointmentLocalSettingsError = error;
      rethrow;
    } finally {
      _appointmentLocalSettingsSaving = false;
      notifyListeners();
    }
  }

  Future<void> selectSavedHome() async {
    final home = _savedHome;
    if (home == null) {
      throw StateError('No saved home is available.');
    }
    await saveAppointmentDepartureSettings(
      AppointmentDepartureSettings(
        originLabel: home.label,
        expectedTravelMinutes:
            _appointmentDepartureSettings.expectedTravelMinutes,
        safetyBufferMinutes: _appointmentDepartureSettings.safetyBufferMinutes,
      ),
    );
  }

  Future<List<Appointment>> _loadAppointments({required bool sample}) async {
    final list = await _repo.fetchAppointments(sample: sample);
    _appointments = list;
    return list;
  }

  void retryAppointments() {
    _mutationError = null;
    _appointmentsFuture = _track(_loadAppointments(sample: _sample));
    notifyListeners();
  }

  void loadSampleAppointments() {
    _sample = true;
    _chosenRoute = null;
    _mutationError = null;
    _appointmentsFuture = _track(_loadAppointments(sample: true));
    notifyListeners();
  }

  void retryLastTrain() {
    _lastTrainFuture = _track(_repo.fetchLastTrain());
    notifyListeners();
  }

  Future<List<RouteOption>> fetchRoutes(
    String appointmentId,
    RouteSort sort,
  ) =>
      _repo.fetchRoutes(appointmentId, sort);

  Future<List<Line2TimetableRecord>> fetchLine2Timetable(String weekTag) =>
      _line2TimetableRepository.recordsFor(weekTag);

  Future<int> loadAppointmentDestinationWalkingMinutes(String appointmentId) =>
      _appointmentLocalSettingsStore
          .loadDestinationWalkingMinutes(appointmentId);

  Future<void> saveAppointmentDestinationWalkingMinutes(
    String appointmentId,
    int minutes,
  ) =>
      _appointmentLocalSettingsStore.saveDestinationWalkingMinutes(
        appointmentId,
        minutes,
      );

  Future<Line2LastTrainRecommendation?> calculateLine2LastTrain({
    required String originStation,
    required String destinationStation,
    required String weekTag,
    required int walkingMinutes,
    required DateTime serviceDayStart,
    required DateTime now,
  }) async {
    final timetable = await _line2TimetableRepository.recordsFor(weekTag);
    return calculateLastTrainRecommendation(
      timetable: timetable,
      originStation: originStation,
      destinationStation: destinationStation,
      weekTag: weekTag,
      walkingMinutes: walkingMinutes,
      serviceDayStart: serviceDayStart,
      now: now,
    );
  }

  Future<void> scheduleLastTrainAlarm({
    required DateTime recommendedLeaveAt,
    required String originStation,
    required String destinationStation,
  }) async {
    await _departureAlarmService.scheduleDeparture(
      recommendedLeaveAt: recommendedLeaveAt,
      originStation: originStation,
      destinationStation: destinationStation,
    );
    _lastTrainAlarmOn = true;
    notifyListeners();
  }

  Future<void> cancelLastTrainAlarm() async {
    await _departureAlarmService.cancelDeparture();
    _lastTrainAlarmOn = false;
    notifyListeners();
  }

  Future<void> scheduleAppointmentAlarm({
    required String appointmentId,
    required String appointmentTitle,
    required DateTime recommendedLeaveAt,
  }) =>
      _departureAlarmService.scheduleAppointmentDeparture(
        appointmentId: appointmentId,
        appointmentTitle: appointmentTitle,
        recommendedLeaveAt: recommendedLeaveAt,
      );

  Future<void> cancelAppointmentAlarm({
    required String appointmentId,
  }) =>
      _departureAlarmService.cancelAppointmentDeparture(
        appointmentId: appointmentId,
      );

  Future<bool> hasAppointmentAlarm({
    required String appointmentId,
  }) =>
      _departureAlarmService.hasAppointmentDeparture(
        appointmentId: appointmentId,
      );

  void setOrigin(OriginResult result) {
    _originLabel = result.label;
    _originAddress = result.address;
    notifyListeners();
  }

  /// POST /appointments — 새 일정 생성
  Future<Appointment?> createSchedule(Appointment draft) async {
    _isSaving = true;
    _mutationError = null;
    notifyListeners();
    try {
      final created = await _repo.createAppointment(draft);
      _chosenRoute = null;
      if (_sample) {
        _sample = false;
        _appointments = [created];
      } else {
        _appointments = [created, ..._appointments];
      }
      _appointmentsFuture = Future.value(List.unmodifiable(_appointments));
      return created;
    } catch (e) {
      _mutationError = '일정을 저장하지 못했어요.';
      debugPrint('createSchedule error: $e');
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteAppointment(String id) async {
    if (_sample) {
      _mutationError = '예시 약속은 서버에 저장된 일정이 아니므로 삭제할 수 없어요.';
      notifyListeners();
      return false;
    }
    _isSaving = true;
    _mutationError = null;
    notifyListeners();
    try {
      await _repo.deleteAppointment(id);
      _appointments = _appointments.where((item) => item.id != id).toList();
      _appointmentsFuture = Future.value(List.unmodifiable(_appointments));
      _chosenRoute = null;
      return true;
    } catch (error) {
      _mutationError = '약속을 삭제하지 못했어요. 다시 시도해 주세요.';
      debugPrint('deleteAppointment error: $error');
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// PATCH /appointments/:id — 준비 단계 체크 상태 저장
  Future<bool> togglePrepStep(
    Appointment appointment,
    int index,
    bool done,
  ) async {
    final updatedPrep = [
      for (var i = 0; i < appointment.prep.length; i++)
        i == index
            ? appointment.prep[i].copyWith(done: done)
            : appointment.prep[i],
    ];
    return _patchAppointment(
      appointment,
      {'prep': updatedPrep.map((e) => e.toJson()).toList()},
      localFallback: appointment.copyWith(prep: updatedPrep),
    );
  }

  Future<bool> updateAppointmentStations(
    Appointment appointment, {
    required String? departureStation,
    required String? destinationStation,
  }) =>
      _patchAppointment(
        appointment,
        {
          'departureStation': departureStation,
          'destinationStation': destinationStation,
        },
        localFallback: appointment.copyWith(
          departureStation: departureStation,
          clearDepartureStation: departureStation == null,
          destinationStation: destinationStation,
          clearDestinationStation: destinationStation == null,
        ),
      );

  /// PATCH /appointments/:id — 선택한 경로를 일정에 반영
  Future<bool> selectRoute(Appointment appointment, RouteOption route) async {
    _chosenRoute = route;
    final recommended = RouteSummary(
      durationMin: route.durationMin,
      transfers: route.transfers,
      walkMin: route.walkMin,
    );
    final patch = {
      'leaveInMin': route.leaveInMin,
      'leaveAt': route.departAt,
      'etaAt': route.arriveAt,
      'slackMin': route.slackMin,
      'recommended': recommended.toJson(),
    };
    return _patchAppointment(
      appointment,
      patch,
      localFallback: appointment.copyWith(
        leaveInMin: route.leaveInMin,
        leaveAt: route.departAt,
        etaAt: route.arriveAt,
        slackMin: route.slackMin,
        recommended: recommended,
      ),
    );
  }

  Future<bool> _patchAppointment(
    Appointment appointment,
    Map<String, dynamic> fields, {
    required Appointment localFallback,
  }) async {
    if (_sample) {
      _replaceLocalAppointment(localFallback);
      return true;
    }
    _isSaving = true;
    _mutationError = null;
    notifyListeners();
    try {
      final updated = await _repo.patchAppointment(appointment.id, fields);
      _replaceLocalAppointment(updated);
      return true;
    } catch (e) {
      _mutationError = '일정 변경을 저장하지 못했어요.';
      debugPrint('patchAppointment error: $e');
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void _replaceLocalAppointment(Appointment updated) {
    _appointments = [
      for (final item in _appointments) item.id == updated.id ? updated : item,
    ];
    _appointmentsFuture = Future.value(List.unmodifiable(_appointments));
  }
}
