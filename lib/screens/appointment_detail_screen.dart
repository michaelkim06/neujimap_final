import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/appointment_departure_calculator.dart';
import '../data/departure_alarm_service.dart';
import '../data/appointment_line2_departure_calculator.dart';
import '../data/line2_service_day_resolver.dart';
import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import 'appointment_departure_settings_dialog.dart';

class AppointmentDetailScreen extends StatefulWidget {
  final Appointment appointment;
  final ValueChanged<Appointment>? onOpenDemoRoutes;

  const AppointmentDetailScreen({
    super.key,
    required this.appointment,
    this.onOpenDemoRoutes,
  });

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  final _stationFormKey = GlobalKey<FormState>();
  late Appointment _appointment;
  late DateTime _now;
  Timer? _countdownTimer;
  String? _departureStation;
  String? _destinationStation;
  String? _recommendedDepartureStation;
  List<String> _stations = const [];
  late final Line2ServiceDayResolver _serviceDayResolver;
  bool _loadingStations = true;
  bool _savingStations = false;
  bool _loadingAutomaticDeparture = true;
  bool _savingDestinationWalking = false;
  bool _appointmentAlarmLoading = true;
  bool _appointmentAlarmBusy = false;
  bool _appointmentAlarmOn = false;
  bool _deletingAppointment = false;
  bool _stationsDirty = false;
  Object? _stationLoadError;
  String? _stationErrorMessage;
  Object? _automaticCalculationError;
  String? _automaticUnavailableReason;
  String? _automaticScheduleLabel;
  AppointmentLine2DepartureRecommendation? _automaticRecommendation;
  int _destinationWalkingMinutes = 0;
  String? _destinationWalkingError;
  String? _deleteErrorMessage;
  String? _appointmentAlarmError;
  int _automaticCalculationVersion = 0;

  @override
  void initState() {
    super.initState();
    _serviceDayResolver = Line2ServiceDayResolver();
    _appointment = widget.appointment;
    _departureStation = _appointment.departureStation;
    _destinationStation = _appointment.destinationStation;
    _now = DateTime.now();
    _countdownTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadStations();
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _serviceDayResolver.dispose();
    super.dispose();
  }

  Future<void> _loadStations() async {
    setState(() {
      _loadingStations = true;
      _stationLoadError = null;
    });
    try {
      final vm = context.read<ScheduleViewModel>();
      final records = await vm.fetchLine2Timetable('DAY');
      await vm.appointmentLocalSettingsReady;
      final destinationWalkingMinutes =
          await vm.loadAppointmentDestinationWalkingMinutes(_appointment.id);
      final stations =
          records.map((record) => record.stationName).toSet().toList()..sort();
      if (!mounted) return;

      final savedStation = vm.savedHome?.line2StationName;
      final recommendedStation =
          savedStation != null && stations.contains(savedStation)
              ? savedStation
              : null;
      final departureStation =
          _appointment.departureStation ?? recommendedStation;
      setState(() {
        _stations = stations;
        _destinationWalkingMinutes = destinationWalkingMinutes;
        _loadingStations = false;
        _recommendedDepartureStation = recommendedStation;
        _departureStation = departureStation;
        _destinationStation = _appointment.destinationStation;
        _stationsDirty = departureStation != _appointment.departureStation;
      });
      await _calculateAutomaticDeparture();
      await _loadAppointmentAlarmState();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingStations = false;
        _stationLoadError = error;
        _loadingAutomaticDeparture = false;
        _automaticUnavailableReason = '2호선 시간표 또는 약속별 설정을 불러오지 못했어요.';
        _appointmentAlarmLoading = false;
      });
    }
  }

  Future<void> _loadAppointmentAlarmState() async {
    if (!mounted) return;
    try {
      final isScheduled = await context
          .read<ScheduleViewModel>()
          .hasAppointmentAlarm(appointmentId: _appointment.id);
      if (!mounted) return;
      setState(() {
        _appointmentAlarmOn = isScheduled;
        _appointmentAlarmLoading = false;
        _appointmentAlarmError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _appointmentAlarmLoading = false;
        _appointmentAlarmError = '예약된 약속 알람을 확인하지 못했어요: $error';
      });
    }
  }

  Future<void> _toggleAppointmentAlarm(
    bool enabled,
    DateTime? recommendedDeparture,
  ) async {
    if (_appointmentAlarmBusy) return;
    if (enabled &&
        (recommendedDeparture == null ||
            !recommendedDeparture.isAfter(DateTime.now()))) {
      return;
    }

    setState(() {
      _appointmentAlarmBusy = true;
      _appointmentAlarmError = null;
    });
    try {
      final vm = context.read<ScheduleViewModel>();
      if (enabled) {
        await vm.scheduleAppointmentAlarm(
          appointmentId: _appointment.id,
          appointmentTitle: _appointment.title,
          recommendedLeaveAt: recommendedDeparture!,
        );
      } else {
        await vm.cancelAppointmentAlarm(appointmentId: _appointment.id);
      }
      if (!mounted) return;
      setState(() => _appointmentAlarmOn = enabled);
    } on DepartureAlarmException catch (error) {
      if (mounted) setState(() => _appointmentAlarmError = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _appointmentAlarmError = '약속 알람 작업에 실패했어요: $error');
      }
    } finally {
      if (mounted) setState(() => _appointmentAlarmBusy = false);
    }
  }

  void _onStationChanged({required bool departure, String? station}) {
    final changed = departure
        ? _departureStation != station
        : _destinationStation != station;
    if (!changed) return;
    setState(() {
      if (departure) {
        _departureStation = station;
      } else {
        _destinationStation = station;
      }
      _stationsDirty = _departureStation != _appointment.departureStation ||
          _destinationStation != _appointment.destinationStation;
      _stationErrorMessage = null;
    });
    unawaited(_calculateAutomaticDeparture());
  }

  Future<void> _saveStations() async {
    if (!_stationFormKey.currentState!.validate()) return;
    setState(() {
      _savingStations = true;
      _stationErrorMessage = null;
    });

    final vm = context.read<ScheduleViewModel>();
    try {
      final saved = await vm.updateAppointmentStations(
        _appointment,
        departureStation: _departureStation,
        destinationStation: _destinationStation,
      );
      if (!mounted) return;
      if (!saved) {
        setState(() {
          _stationErrorMessage = vm.mutationError ?? '역 선택을 저장하지 못했어요.';
        });
        return;
      }

      final updated = vm.appointments.firstWhere(
        (appointment) => appointment.id == _appointment.id,
        orElse: () => _appointment.copyWith(
          departureStation: _departureStation,
          clearDepartureStation: _departureStation == null,
          destinationStation: _destinationStation,
          clearDestinationStation: _destinationStation == null,
        ),
      );
      setState(() {
        _appointment = updated;
        _departureStation = updated.departureStation;
        _destinationStation = updated.destinationStation;
        _stationsDirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('약속의 역 정보를 저장했어요.')),
      );
    } finally {
      if (mounted) setState(() => _savingStations = false);
    }
  }

  Future<void> _editDepartureSettings() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const AppointmentDepartureSettingsDialog(),
    );
    if (mounted) await _calculateAutomaticDeparture();
  }

  Future<void> _editDestinationWalkingMinutes() async {
    final selectedMinutes = await showDialog<int>(
      context: context,
      builder: (_) => _DestinationWalkingMinutesDialog(
        initialMinutes: _destinationWalkingMinutes,
      ),
    );
    if (selectedMinutes == null || !mounted) return;

    setState(() {
      _savingDestinationWalking = true;
      _destinationWalkingError = null;
    });
    try {
      await context
          .read<ScheduleViewModel>()
          .saveAppointmentDestinationWalkingMinutes(
            _appointment.id,
            selectedMinutes,
          );
      if (!mounted) return;
      setState(() => _destinationWalkingMinutes = selectedMinutes);
      await _calculateAutomaticDeparture();
    } catch (_) {
      if (mounted) {
        setState(() => _destinationWalkingError = '도보 시간을 저장하지 못했어요.');
      }
    } finally {
      if (mounted) setState(() => _savingDestinationWalking = false);
    }
  }

  Future<void> _calculateAutomaticDeparture() async {
    final calculationVersion = ++_automaticCalculationVersion;
    setState(() {
      _loadingAutomaticDeparture = true;
      _automaticCalculationError = null;
      _automaticUnavailableReason = null;
      _automaticScheduleLabel = null;
      _automaticRecommendation = null;
    });

    void finishUnavailable(String reason, {Object? error}) {
      if (!mounted || calculationVersion != _automaticCalculationVersion) {
        return;
      }
      setState(() {
        _loadingAutomaticDeparture = false;
        _automaticUnavailableReason = reason;
        _automaticCalculationError = error;
      });
    }

    final arrivalAt = appointmentArrivalDateTime(_appointment);
    final originStation = _departureStation;
    final destinationStation = _destinationStation;
    if (_stationLoadError != null) {
      finishUnavailable('2호선 역 목록을 불러오지 못했어요.');
      return;
    }
    if (arrivalAt == null) {
      finishUnavailable('약속 날짜와 도착 시각을 확인해 주세요.');
      return;
    }
    if (originStation == null || destinationStation == null) {
      finishUnavailable('출발역과 도착역을 선택해 주세요.');
      return;
    }

    final serviceDayStart = line2ServiceDayStartForAppointment(arrivalAt);
    final weekTag = _serviceDayResolver.weekTagFor(serviceDayStart);
    if (weekTag == null) {
      finishUnavailable(
        '일요일·공휴일 또는 지원하지 않는 연도의 시간표는 계산할 수 없어요.',
      );
      return;
    }

    final vm = context.read<ScheduleViewModel>();
    final savedHome = vm.savedHome;
    final originWalkingMinutes = savedHome?.line2StationName == originStation
        ? savedHome?.walkingMinutes ?? 0
        : 0;
    try {
      final timetable = await vm.fetchLine2Timetable(weekTag);
      final recommendation = calculateAppointmentLine2Departure(
        timetable: timetable,
        originStation: originStation,
        destinationStation: destinationStation,
        weekTag: weekTag,
        serviceDayStart: serviceDayStart,
        appointmentArrivalAt: arrivalAt,
        originWalkingMinutes: originWalkingMinutes,
        destinationWalkingMinutes: _destinationWalkingMinutes,
        safetyBufferMinutes:
            vm.appointmentDepartureSettings.safetyBufferMinutes,
      );
      if (!mounted || calculationVersion != _automaticCalculationVersion) {
        return;
      }
      setState(() {
        _loadingAutomaticDeparture = false;
        _automaticRecommendation = recommendation;
        _automaticUnavailableReason = recommendation == null
            ? '조건에 맞는 직통 열차가 없어요. 지선·환승·지원되지 않는 역은 계산할 수 없습니다.'
            : null;
        _automaticScheduleLabel =
            '${weekTag == 'DAY' ? '평일' : '토요일'} 시간표 · 운행 기준일 ${_formatDate(serviceDayStart)}';
      });
    } catch (error) {
      finishUnavailable(
        '시간표를 불러오거나 계산하지 못했어요.',
        error: error,
      );
    }
  }

  Future<void> _confirmDeleteAppointment(ScheduleViewModel vm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('약속 삭제'),
        content: Text('"${_appointment.title}" 약속을 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            key: const Key('confirm-delete-appointment'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingAppointment = true;
      _deleteErrorMessage = null;
    });
    final deleted = await vm.deleteAppointment(_appointment.id);
    if (!mounted) return;
    if (!deleted) {
      setState(() {
        _deletingAppointment = false;
        _deleteErrorMessage = vm.mutationError ?? '약속을 삭제하지 못했어요.';
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScheduleViewModel>();
    final arrivalAt = appointmentArrivalDateTime(_appointment);
    final settings = vm.appointmentDepartureSettings;
    final recommendedDeparture = calculateRecommendedDepartureTime(
      appointmentArrivalAt: arrivalAt,
      expectedTravelMinutes: settings.expectedTravelMinutes,
      safetyBufferMinutes: settings.safetyBufferMinutes,
    );

    return PopScope(
      canPop: !_deletingAppointment,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          titleSpacing: 0,
          title: const Row(
            children: [
              Hero(
                tag: neujimapBrandHeroTag,
                child: Icon(Icons.train, color: AppColors.night, size: 24),
              ),
              SizedBox(width: 8),
              Text('약속 상세'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding:
                  const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 24),
              children: [
                _appointmentSummary(arrivalAt),
                const SizedBox(height: 12),
                _stationSelection(),
                const SizedBox(height: 12),
                _departureCard(
                  vm: vm,
                  arrivalAt: arrivalAt,
                  recommendedDeparture: recommendedDeparture,
                ),
                if (_appointment.prep.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _prepTimeline(vm),
                ],
                if (widget.onOpenDemoRoutes != null) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => widget.onOpenDemoRoutes!(_appointment),
                      icon: const Icon(Icons.route_outlined, size: 18),
                      label: const Text('데모 경로 보기'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('delete-appointment-button'),
                  onPressed: _deletingAppointment || vm.isSaving
                      ? null
                      : () => _confirmDeleteAppointment(vm),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  icon: _deletingAppointment
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline),
                  label: Text(
                    _deletingAppointment ? '삭제 중…' : '약속 삭제',
                  ),
                ),
                if (_deleteErrorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _deleteErrorMessage!,
                    key: const Key('delete-appointment-error'),
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _appointmentSummary(DateTime? arrivalAt) => Container(
        key: const Key('appointment-detail-summary'),
        padding: const EdgeInsets.all(16),
        decoration: cardBox(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _appointment.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            _detailRow('장소', _appointment.place),
            _detailRow(
              '도착',
              arrivalAt == null ? '날짜 또는 시각 정보 없음' : _formatDateTime(arrivalAt),
            ),
          ],
        ),
      );

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 52,
              child: Text(
                label,
                style: const TextStyle(color: AppColors.subText),
              ),
            ),
            Expanded(child: Text(value)),
          ],
        ),
      );

  Widget _stationSelection() => Container(
        key: const Key('appointment-station-selection'),
        padding: const EdgeInsets.all(14),
        decoration: cardBox(),
        child: Form(
          key: _stationFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '2호선 역 (선택)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                '시간표의 직통 열차만 계산하며 지선·환승은 지원하지 않아요.',
                style: TextStyle(fontSize: 12, color: AppColors.subText),
              ),
              if (_loadingStations) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(),
              ] else if (_stationLoadError != null) ...[
                const SizedBox(height: 8),
                _savedStationLabels(),
                Text(
                  '2호선 역 목록을 불러오지 못했습니다: $_stationLoadError',
                  style: const TextStyle(
                    color: AppColors.subText,
                    fontSize: 12,
                  ),
                ),
                TextButton(
                  onPressed: _savingStations ? null : _loadStations,
                  child: const Text('역 목록 다시 불러오기'),
                ),
              ] else if (_stations.isEmpty) ...[
                const SizedBox(height: 8),
                _savedStationLabels(),
                const Text(
                  '선택할 수 있는 2호선 역 정보가 없습니다.',
                  style: TextStyle(color: AppColors.subText, fontSize: 12),
                ),
              ] else ...[
                const SizedBox(height: 10),
                _stationField(
                  key: 'appointment-departure-station-field',
                  label: '출발역 (선택)',
                  selectedStation: _departureStation,
                  recommendedStation: _recommendedDepartureStation,
                  onChanged: (station) => _onStationChanged(
                    departure: true,
                    station: station,
                  ),
                ),
                const SizedBox(height: 10),
                _stationField(
                  key: 'appointment-destination-station-field',
                  label: '도착역 (선택)',
                  selectedStation: _destinationStation,
                  recommendedStation: null,
                  onChanged: (station) => _onStationChanged(
                    departure: false,
                    station: station,
                  ),
                ),
                if (_stationsDirty) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      key: const Key('save-appointment-stations'),
                      onPressed: _savingStations ? null : _saveStations,
                      child: _savingStations
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('역 선택 저장'),
                    ),
                  ),
                ],
                if (_stationErrorMessage != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _stationErrorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      );

  Widget _savedStationLabels() => Column(
        children: [
          _detailRow('출발역', _appointment.departureStation ?? '미설정'),
          _detailRow('도착역', _appointment.destinationStation ?? '미설정'),
          const SizedBox(height: 8),
        ],
      );

  Widget _stationField({
    required String key,
    required String label,
    required String? selectedStation,
    required String? recommendedStation,
    required ValueChanged<String?> onChanged,
  }) =>
      Autocomplete<String>(
        key: ValueKey(key),
        initialValue: TextEditingValue(text: selectedStation ?? ''),
        optionsBuilder: (value) {
          final query = value.text.trim();
          final options = _stations
              .where((station) => query.isEmpty || station.contains(query))
              .toList();
          if (recommendedStation != null &&
              options.remove(recommendedStation)) {
            options.insert(0, recommendedStation);
          }
          return options;
        },
        onSelected: onChanged,
        optionsViewBuilder: (context, onSelected, options) {
          final stations = options.toList();
          return Align(
            alignment: Alignment.topLeft,
            child: Material(
              color: Colors.white,
              elevation: 4,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: stations.length,
                  itemBuilder: (context, index) {
                    final station = stations[index];
                    final isHomeRecommendation = recommendedStation == station;
                    return InkWell(
                      key: Key(
                        isHomeRecommendation
                            ? 'home-recommended-station-option'
                            : 'appointment-station-option-$station',
                      ),
                      onTap: () => onSelected(station),
                      child: Ink(
                        decoration: BoxDecoration(
                          color: isHomeRecommendation
                              ? const Color(0xFFFFF8E1)
                              : Colors.white,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  station,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isHomeRecommendation)
                                const Text(
                                  '내 집 추천',
                                  style: TextStyle(
                                    color: Color(0xFF8A6D00),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
        fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
          return TextFormField(
            key: ValueKey('$key-input'),
            controller: controller,
            focusNode: focusNode,
            enabled: !_savingStations,
            decoration: InputDecoration(
              labelText: label,
              hintText: '역 이름을 검색하고 목록에서 선택',
              border: const OutlineInputBorder(),
              suffixIcon: controller.text.isEmpty
                  ? const Icon(Icons.train_outlined)
                  : IconButton(
                      tooltip: '$label 지우기',
                      onPressed: _savingStations
                          ? null
                          : () {
                              controller.clear();
                              onChanged(null);
                            },
                      icon: const Icon(Icons.close),
                    ),
            ),
            onChanged: (value) {
              final candidate = value.trim();
              onChanged(
                _stations.contains(candidate) ? candidate : null,
              );
            },
            validator: (value) {
              final candidate = value?.trim() ?? '';
              if (candidate.isEmpty || _stations.contains(candidate)) {
                return null;
              }
              return '2호선 역 목록에서 선택해 주세요.';
            },
          );
        },
      );

  Widget _departureCard({
    required ScheduleViewModel vm,
    required DateTime? arrivalAt,
    required DateTime? recommendedDeparture,
  }) {
    final settings = vm.appointmentDepartureSettings;
    final travelTimeLabel = settings.expectedTravelMinutes == null
        ? '이동 시간 미입력'
        : '이동 ${settings.expectedTravelMinutes}분';
    final recommendation = _automaticRecommendation;
    final savedHome = vm.savedHome;
    final savedHomeWalkingMinutes = recommendation != null &&
            savedHome?.line2StationName ==
                recommendation.originRecord.stationName
        ? savedHome?.walkingMinutes
        : null;
    final originWalkingSummary = savedHomeWalkingMinutes != null
        ? '출발역까지 도보 $savedHomeWalkingMinutes분 (내 집 설정)'
        : '출발역까지 도보 미설정 (0분 적용)';
    return Container(
      key: const Key('appointment-departure-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.night,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '권장 출발 시각',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (vm.appointmentLocalSettingsLoading)
            const LinearProgressIndicator()
          else if (vm.appointmentLocalSettingsError != null) ...[
            const Text(
              '출발 설정 또는 시간표 설정을 불러오지 못했어요.',
              style: TextStyle(color: Colors.white),
            ),
            TextButton(
              onPressed: vm.appointmentLocalSettingsSaving
                  ? null
                  : vm.loadAppointmentLocalSettings,
              child: const Text('다시 시도'),
            ),
          ] else if (_loadingAutomaticDeparture) ...[
            const Text(
              '시간표 기반 계산 중',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ] else if (recommendation != null) ...[
            const Text(
              '시간표 기반 직통 열차',
              key: Key('timetable-departure-source'),
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(recommendation.recommendedLeaveAt),
              key: const Key('timetable-recommended-leave-time'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              _formatDate(recommendation.recommendedLeaveAt),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            Text(
              '열차 ${_formatDateTime(recommendation.trainDepartureAt)} 출발'
              ' → ${_formatDateTime(recommendation.destinationArrivalAt)} 도착',
              key: const Key('timetable-matched-train-times'),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            if (_automaticScheduleLabel != null)
              Text(
                _automaticScheduleLabel!,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            Text(
              '$originWalkingSummary'
              ' · 승차 전 여유 ${recommendation.safetyBufferMinutes}분'
              ' · 역에서 약속 장소까지 ${recommendation.destinationWalkingMinutes}분',
              key: const Key('timetable-departure-buffer-summary'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              _countdownLabel(
                recommendation.recommendedLeaveAt.difference(_now),
              ),
              key: const Key('timetable-departure-countdown'),
              style: const TextStyle(color: Colors.white),
            ),
          ] else ...[
            const Text(
              '시간표 기반 계산 불가',
              key: Key('timetable-departure-unavailable'),
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              _automaticUnavailableReason ?? '시간표 기반 결과를 확인할 수 없어요.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (_automaticCalculationError != null)
              TextButton(
                onPressed: _loadingAutomaticDeparture
                    ? null
                    : _calculateAutomaticDeparture,
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('시간표 다시 확인'),
              ),
            const Divider(color: Colors.white24, height: 20),
            const Text(
              '수동 계산',
              key: Key('manual-departure-fallback'),
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (recommendedDeparture == null) ...[
              const SizedBox(height: 4),
              const Text(
                '출발 정보 입력 필요',
                key: Key('departure-information-required'),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                arrivalAt == null
                    ? '약속 날짜와 도착 시각을 확인해 주세요.'
                    : '수동 이동 시간을 입력하면 별도로 계산할 수 있어요.',
                style: const TextStyle(color: Colors.white70),
              ),
            ] else ...[
              Text(
                _formatTime(recommendedDeparture),
                key: const Key('recommended-departure-time'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _formatDate(recommendedDeparture),
                key: const Key('recommended-departure-date'),
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                _countdownLabel(recommendedDeparture.difference(_now)),
                key: const Key('departure-countdown'),
                style: const TextStyle(color: Colors.white),
              ),
            ],
            const SizedBox(height: 4),
            const Text(
              '수동 결과는 입력한 전체 이동 시간 기준이며, 시간표 결과와 별도입니다.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (!vm.appointmentLocalSettingsLoading &&
              vm.appointmentLocalSettingsError == null) ...[
            _appointmentAlarmControl(
              recommendation?.recommendedLeaveAt ??
                  (_loadingAutomaticDeparture ? null : recommendedDeparture),
              departureCalculating: _loadingAutomaticDeparture,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (recommendation == null)
                  Expanded(
                    child: Text(
                      '$travelTimeLabel + 안전 여유 ${settings.safetyBufferMinutes}분',
                      key: const Key('departure-time-input-summary'),
                      style:
                          const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  )
                else
                  const Spacer(),
                TextButton.icon(
                  key: const Key('edit-appointment-departure-settings'),
                  onPressed: vm.appointmentLocalSettingsSaving
                      ? null
                      : _editDepartureSettings,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(
                    settings.expectedTravelMinutes == null ? '입력' : '수정',
                  ),
                ),
              ],
            ),
          ],
          if (settings.originLabel.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '출발지 표시명: ${settings.originLabel}',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (!vm.appointmentLocalSettingsLoading &&
              vm.appointmentLocalSettingsError == null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('edit-destination-walking-minutes'),
                onPressed: _savingDestinationWalking
                    ? null
                    : _editDestinationWalkingMinutes,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.directions_walk, size: 16),
                label: Text(
                  '역→약속 장소 도보 $_destinationWalkingMinutes분 수정',
                ),
              ),
            ),
            if (_destinationWalkingError != null)
              Text(
                _destinationWalkingError!,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            if (recommendation == null)
              const Text(
                '이동 시간은 직접 입력한 값이며 역에서 자동 계산하지 않습니다.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
          ],
        ],
      ),
    );
  }

  Widget _appointmentAlarmControl(
    DateTime? recommendedDeparture, {
    required bool departureCalculating,
  }) {
    final unavailableReason = departureCalculating
        ? '권장 출발 시각 계산 중…'
        : _appointmentAlarmLoading
            ? '예약된 알람 확인 중…'
        : recommendedDeparture == null
            ? '권장 출발 시각을 계산할 수 없어 알람을 설정할 수 없어요.'
            : !recommendedDeparture.isAfter(_now)
                ? '권장 출발 시각이 지나 알람을 설정할 수 없어요.'
                : null;
    final message = _appointmentAlarmError ?? unavailableReason;
    final canSchedule = !_appointmentAlarmLoading &&
        !departureCalculating &&
        !_appointmentAlarmBusy &&
        recommendedDeparture != null &&
        recommendedDeparture.isAfter(_now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: Colors.transparent,
          child: CheckboxListTile(
            key: const Key('appointment-departure-alarm'),
            value: _appointmentAlarmOn,
            onChanged: canSchedule
                ? (enabled) => _toggleAppointmentAlarm(
                      enabled ?? false,
                      recommendedDeparture,
                    )
                : null,
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: Colors.white,
            checkColor: AppColors.night,
            side: const BorderSide(color: Colors.white70),
            title: const Text(
              '알람 설정',
              style: TextStyle(color: Colors.white),
            ),
            secondary: _appointmentAlarmBusy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : null,
          ),
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(left: 48),
            child: Text(
              message,
              key: const Key('appointment-alarm-message'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _prepTimeline(ScheduleViewModel vm) => Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 16, 6),
        decoration: cardBox(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 8, bottom: 2),
              child: Text(
                '준비 체크리스트',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            for (var index = 0; index < _appointment.prep.length; index++)
              _prepRow(vm, index),
          ],
        ),
      );

  Widget _prepRow(ScheduleViewModel vm, int index) {
    final step = _appointment.prep[index];
    final checked = step.done;
    final color = checked
        ? AppColors.faint
        : (step.isDeparture ? AppColors.urgent : AppColors.text);
    return CheckboxListTile(
      value: checked,
      onChanged: vm.isSaving
          ? null
          : (value) async {
              final saved = await vm.togglePrepStep(
                _appointment,
                index,
                value ?? false,
              );
              if (!saved && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(vm.mutationError ?? '변경 사항을 저장하지 못했어요'),
                  ),
                );
              } else if (saved && mounted) {
                setState(() {
                  _appointment = vm.appointments.firstWhere(
                    (appointment) => appointment.id == _appointment.id,
                    orElse: () => _appointment,
                  );
                });
              }
            },
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: EdgeInsets.zero,
      activeColor: AppColors.primary,
      side: BorderSide(
        color: step.isDeparture ? AppColors.urgent : AppColors.primary,
        width: 2,
      ),
      title: Text(
        step.label,
        style: TextStyle(
          fontSize: 14,
          color: color,
          fontWeight: step.isDeparture ? FontWeight.w700 : FontWeight.w500,
          decoration: checked ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }

  String _formatDateTime(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _formatTime(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _formatDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  String _countdownLabel(Duration remaining) {
    if (remaining <= Duration.zero) return '권장 출발 시각이 지났어요.';
    final totalMinutes = (remaining.inSeconds + 59) ~/ 60;
    final days = totalMinutes ~/ (24 * 60);
    final hours = (totalMinutes ~/ 60) % 24;
    final minutes = totalMinutes % 60;
    if (days > 0) return '출발까지 $days일 $hours시간 $minutes분';
    if (totalMinutes >= 60) {
      return '출발까지 ${totalMinutes ~/ 60}시간 $minutes분';
    }
    return '출발까지 $totalMinutes분';
  }
}

class _DestinationWalkingMinutesDialog extends StatefulWidget {
  final int initialMinutes;

  const _DestinationWalkingMinutesDialog({required this.initialMinutes});

  @override
  State<_DestinationWalkingMinutesDialog> createState() =>
      _DestinationWalkingMinutesDialogState();
}

class _DestinationWalkingMinutesDialogState
    extends State<_DestinationWalkingMinutesDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final minutes = int.tryParse(_controller.text.trim());
    if (minutes == null || minutes < 0) {
      setState(() => _errorText = '0 이상의 분을 입력해 주세요.');
      return;
    }
    Navigator.pop(context, minutes);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('약속 장소까지 도보 시간'),
        content: TextField(
          key: const Key('destination-walking-minutes-field'),
          controller: _controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: '도착역에서 약속 장소까지 (분)',
            helperText: '기본값은 0분입니다.',
            errorText: _errorText,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: _save,
            child: const Text('저장'),
          ),
        ],
      );
}
