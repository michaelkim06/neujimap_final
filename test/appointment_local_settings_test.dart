import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/appointment_local_settings.dart';
import 'package:neujimap_v2/models.dart';
import 'package:neujimap_v2/schedule_repository.dart';
import 'package:neujimap_v2/schedule_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySettingsStore implements AppointmentLocalSettingsStore {
  SavedHomeProfile? home;
  AppointmentDepartureSettings settings = const AppointmentDepartureSettings();
  final Map<String, int> destinationWalkingMinutes = {};

  @override
  Future<void> deleteSavedHome() async {
    home = null;
  }

  @override
  Future<AppointmentDepartureSettings> loadDepartureSettings() async =>
      settings;

  @override
  Future<SavedHomeProfile?> loadSavedHome() async => home;

  @override
  Future<void> saveDepartureSettings(
    AppointmentDepartureSettings settings,
  ) async {
    this.settings = settings;
  }

  @override
  Future<void> saveSavedHome(SavedHomeProfile home) async {
    this.home = home;
  }

  @override
  Future<int> loadDestinationWalkingMinutes(String appointmentId) async =>
      destinationWalkingMinutes[appointmentId] ?? 0;

  @override
  Future<void> saveDestinationWalkingMinutes(
    String appointmentId,
    int minutes,
  ) async {
    destinationWalkingMinutes[appointmentId] = minutes;
  }
}

class _EmptyScheduleRepository implements ScheduleRepository {
  @override
  Future<Appointment> createAppointment(Appointment appointment) =>
      throw UnimplementedError();

  @override
  Future<List<Appointment>> fetchAppointments({bool sample = false}) async =>
      const [];

  @override
  Future<LastTrain?> fetchLastTrain() async => null;

  @override
  Future<List<RouteOption>> fetchRoutes(String appointmentId, RouteSort sort) =>
      throw UnimplementedError();

  @override
  Future<Appointment> patchAppointment(
    String id,
    Map<String, dynamic> fields,
  ) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAppointment(String id) => throw UnimplementedError();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved home persists locally and can be deleted', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesAppointmentSettingsStore();

    await store.saveSavedHome(
      const SavedHomeProfile(
        '한강 아파트 101동',
        line2StationName: '강남역',
        walkingMinutes: 12,
      ),
    );
    await store.saveDepartureSettings(
      const AppointmentDepartureSettings(
        originLabel: '집',
        expectedTravelMinutes: 35,
        safetyBufferMinutes: 10,
      ),
    );

    final reloadedStore = SharedPreferencesAppointmentSettingsStore();
    final savedHome = await reloadedStore.loadSavedHome();
    expect(savedHome?.label, '한강 아파트 101동');
    expect(savedHome?.line2StationName, '강남역');
    expect(savedHome?.walkingMinutes, 12);
    expect(
      await reloadedStore.loadDepartureSettings(),
      isA<AppointmentDepartureSettings>()
          .having((settings) => settings.expectedTravelMinutes, 'travel', 35)
          .having((settings) => settings.safetyBufferMinutes, 'buffer', 10),
    );

    await reloadedStore.deleteSavedHome();
    expect(await reloadedStore.loadSavedHome(), isNull);
  });

  test('saved home can omit a nearby Line 2 station', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesAppointmentSettingsStore();
    await store.saveSavedHome(const SavedHomeProfile('회사 주소'));

    final reloaded = await store.loadSavedHome();
    expect(reloaded?.label, '회사 주소');
    expect(reloaded?.line2StationName, isNull);
    expect(reloaded?.walkingMinutes, isNull);
  });

  test('destination walking minutes are local to each appointment', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPreferencesAppointmentSettingsStore();
    expect(await store.loadDestinationWalkingMinutes('appointment-1'), 0);

    await store.saveDestinationWalkingMinutes('appointment-1', 12);
    await store.saveDestinationWalkingMinutes('appointment-2', 4);

    final reloaded = SharedPreferencesAppointmentSettingsStore();
    expect(await reloaded.loadDestinationWalkingMinutes('appointment-1'), 12);
    expect(await reloaded.loadDestinationWalkingMinutes('appointment-2'), 4);
    await expectLater(
      reloaded.saveDestinationWalkingMinutes('appointment-1', -1),
      throwsArgumentError,
    );
  });

  test('selecting saved home changes only the local departure label', () async {
    final store = _MemorySettingsStore();
    final viewModel = ScheduleViewModel(
      repository: _EmptyScheduleRepository(),
      appointmentLocalSettingsStore: store,
    );
    addTearDown(viewModel.dispose);

    await viewModel.loadAppointmentLocalSettings();
    await viewModel.saveHomeProfile(const SavedHomeProfile('집 - 101동'));
    await viewModel.selectSavedHome();

    expect(viewModel.appointmentDepartureSettings.originLabel, '집 - 101동');
    expect(
        viewModel.appointmentDepartureSettings.expectedTravelMinutes, isNull);
    expect(viewModel.appointmentDepartureSettings.safetyBufferMinutes, 5);

    await viewModel.saveHomeProfile(const SavedHomeProfile('집 - 202동'));
    expect(viewModel.appointmentDepartureSettings.originLabel, '집 - 202동');

    await viewModel.deleteSavedHome();
    expect(viewModel.savedHome, isNull);
    expect(viewModel.appointmentDepartureSettings.originLabel, isEmpty);
    expect(
        viewModel.appointmentDepartureSettings.expectedTravelMinutes, isNull);
  });
}
