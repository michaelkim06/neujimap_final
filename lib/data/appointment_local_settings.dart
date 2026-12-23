import 'package:shared_preferences/shared_preferences.dart';

class SavedHomeProfile {
  final String nameOrAddress;

  const SavedHomeProfile(this.nameOrAddress);

  String get label => nameOrAddress.trim();
}

class AppointmentDepartureSettings {
  final String originLabel;
  final int? expectedTravelMinutes;
  final int safetyBufferMinutes;

  const AppointmentDepartureSettings({
    this.originLabel = '',
    this.expectedTravelMinutes,
    this.safetyBufferMinutes = 5,
  });
}

abstract interface class AppointmentLocalSettingsStore {
  Future<SavedHomeProfile?> loadSavedHome();
  Future<void> saveSavedHome(SavedHomeProfile home);
  Future<void> deleteSavedHome();
  Future<AppointmentDepartureSettings> loadDepartureSettings();
  Future<void> saveDepartureSettings(AppointmentDepartureSettings settings);
}

class SharedPreferencesAppointmentSettingsStore
    implements AppointmentLocalSettingsStore {
  static const _homeKey = 'neujimap.saved_home';
  static const _originLabelKey = 'neujimap.departure_origin_label';
  static const _travelMinutesKey = 'neujimap.expected_travel_minutes';
  static const _safetyBufferKey = 'neujimap.safety_buffer_minutes';

  Future<SharedPreferences> get _preferences =>
      SharedPreferences.getInstance();

  @override
  Future<SavedHomeProfile?> loadSavedHome() async {
    final value = (await _preferences).getString(_homeKey);
    if (value == null || value.trim().isEmpty) return null;
    return SavedHomeProfile(value);
  }

  @override
  Future<void> saveSavedHome(SavedHomeProfile home) async {
    final value = home.label;
    if (value.isEmpty) {
      throw ArgumentError.value(home.nameOrAddress, 'home');
    }
    await (await _preferences).setString(_homeKey, value);
  }

  @override
  Future<void> deleteSavedHome() async {
    await (await _preferences).remove(_homeKey);
  }

  @override
  Future<AppointmentDepartureSettings> loadDepartureSettings() async {
    final preferences = await _preferences;
    final travelMinutes = preferences.getInt(_travelMinutesKey);
    final safetyBufferMinutes = preferences.getInt(_safetyBufferKey) ?? 5;
    if (travelMinutes != null && travelMinutes < 0) {
      throw const FormatException('Stored travel time cannot be negative.');
    }
    if (safetyBufferMinutes < 0) {
      throw const FormatException('Stored safety buffer cannot be negative.');
    }
    return AppointmentDepartureSettings(
      originLabel: preferences.getString(_originLabelKey) ?? '',
      expectedTravelMinutes: travelMinutes,
      safetyBufferMinutes: safetyBufferMinutes,
    );
  }

  @override
  Future<void> saveDepartureSettings(
    AppointmentDepartureSettings settings,
  ) async {
    if ((settings.expectedTravelMinutes != null &&
            settings.expectedTravelMinutes! < 0) ||
        settings.safetyBufferMinutes < 0) {
      throw ArgumentError('Travel and safety minutes must not be negative.');
    }

    final preferences = await _preferences;
    await preferences.setString(
      _originLabelKey,
      settings.originLabel.trim(),
    );
    final travelMinutes = settings.expectedTravelMinutes;
    if (travelMinutes == null) {
      await preferences.remove(_travelMinutesKey);
    } else {
      await preferences.setInt(_travelMinutesKey, travelMinutes);
    }
    await preferences.setInt(_safetyBufferKey, settings.safetyBufferMinutes);
  }
}
