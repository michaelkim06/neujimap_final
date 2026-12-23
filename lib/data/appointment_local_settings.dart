import 'package:shared_preferences/shared_preferences.dart';

class SavedHomeProfile {
  final String nameOrAddress;
  final String? line2StationName;
  final int? walkingMinutes;

  const SavedHomeProfile(
    this.nameOrAddress, {
    this.line2StationName,
    this.walkingMinutes,
  });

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
  Future<int> loadDestinationWalkingMinutes(String appointmentId);
  Future<void> saveDestinationWalkingMinutes(
    String appointmentId,
    int minutes,
  );
}

class SharedPreferencesAppointmentSettingsStore
    implements AppointmentLocalSettingsStore {
  static const _homeKey = 'neujimap.saved_home';
  static const _homeLine2StationKey = 'neujimap.saved_home_line2_station';
  static const _homeWalkingMinutesKey = 'neujimap.saved_home_walking_minutes';
  static const _originLabelKey = 'neujimap.departure_origin_label';
  static const _travelMinutesKey = 'neujimap.expected_travel_minutes';
  static const _safetyBufferKey = 'neujimap.safety_buffer_minutes';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  @override
  Future<SavedHomeProfile?> loadSavedHome() async {
    final preferences = await _preferences;
    final value = preferences.getString(_homeKey);
    if (value == null || value.trim().isEmpty) return null;
    final stationName = preferences.getString(_homeLine2StationKey)?.trim();
    final walkingMinutes = preferences.getInt(_homeWalkingMinutesKey);
    if (stationName == null || stationName.isEmpty) {
      if (walkingMinutes != null) {
        throw const FormatException(
          'Stored home walking time requires a Line 2 station.',
        );
      }
      return SavedHomeProfile(value);
    }
    if (walkingMinutes != null && walkingMinutes < 0) {
      throw const FormatException(
        'Stored home walking time cannot be negative.',
      );
    }
    return SavedHomeProfile(
      value,
      line2StationName: stationName,
      walkingMinutes: walkingMinutes,
    );
  }

  @override
  Future<void> saveSavedHome(SavedHomeProfile home) async {
    final value = home.label;
    if (value.isEmpty) {
      throw ArgumentError.value(home.nameOrAddress, 'home');
    }
    final stationName = home.line2StationName?.trim();
    if (home.walkingMinutes != null && home.walkingMinutes! < 0) {
      throw ArgumentError.value(home.walkingMinutes, 'walkingMinutes');
    }
    if ((stationName == null || stationName.isEmpty) &&
        home.walkingMinutes != null) {
      throw ArgumentError(
        'A saved walking time requires a manually selected Line 2 station.',
      );
    }

    final preferences = await _preferences;
    await preferences.setString(_homeKey, value);
    if (stationName == null || stationName.isEmpty) {
      await preferences.remove(_homeLine2StationKey);
      await preferences.remove(_homeWalkingMinutesKey);
    } else {
      await preferences.setString(_homeLine2StationKey, stationName);
      final walkingMinutes = home.walkingMinutes;
      if (walkingMinutes == null) {
        await preferences.remove(_homeWalkingMinutesKey);
      } else {
        await preferences.setInt(_homeWalkingMinutesKey, walkingMinutes);
      }
    }
  }

  @override
  Future<void> deleteSavedHome() async {
    final preferences = await _preferences;
    await preferences.remove(_homeKey);
    await preferences.remove(_homeLine2StationKey);
    await preferences.remove(_homeWalkingMinutesKey);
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

  @override
  Future<int> loadDestinationWalkingMinutes(String appointmentId) async {
    final preferences = await _preferences;
    final minutes =
        preferences.getInt(_destinationWalkingKey(appointmentId)) ?? 0;
    if (minutes < 0) {
      throw const FormatException(
        'Destination walking time cannot be negative.',
      );
    }
    return minutes;
  }

  @override
  Future<void> saveDestinationWalkingMinutes(
    String appointmentId,
    int minutes,
  ) async {
    if (minutes < 0) {
      throw ArgumentError.value(minutes, 'minutes');
    }
    final preferences = await _preferences;
    await preferences.setInt(_destinationWalkingKey(appointmentId), minutes);
  }

  String _destinationWalkingKey(String appointmentId) {
    final id = appointmentId.trim();
    if (id.isEmpty) {
      throw ArgumentError.value(appointmentId, 'appointmentId');
    }
    return 'neujimap.destination_walking_minutes.$id';
  }
}
