import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/appointment_departure_calculator.dart';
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
  bool _loadingStations = true;
  bool _savingStations = false;
  bool _stationsDirty = false;
  Object? _stationLoadError;
  String? _stationErrorMessage;

  @override
  void initState() {
    super.initState();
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
      final stations =
          records.map((record) => record.stationName).toSet().toList()..sort();
      if (!mounted) return;

      final savedStation = vm.savedHome?.line2StationName;
      final recommendedStation =
          savedStation != null && stations.contains(savedStation)
              ? savedStation
              : null;
      final departureStation = _appointment.departureStation ??
          recommendedStation;
      setState(() {
        _stations = stations;
        _loadingStations = false;
        _recommendedDepartureStation = recommendedStation;
        _departureStation = departureStation;
        _destinationStation = _appointment.destinationStation;
        _stationsDirty =
            departureStation != _appointment.departureStation;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingStations = false;
        _stationLoadError = error;
      });
    }
  }

  void _onStationChanged({required bool departure, String? station}) {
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
          _stationErrorMessage =
              vm.mutationError ?? '역 선택을 저장하지 못했어요.';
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

  Future<void> _editDepartureSettings() => showDialog<void>(
        context: context,
        builder: (_) => const AppointmentDepartureSettingsDialog(),
      );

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

    return Scaffold(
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
            padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 24),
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
            ],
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
              arrivalAt == null
                  ? '날짜 또는 시각 정보 없음'
                  : _formatDateTime(arrivalAt),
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
                '역 선택만으로 이동 시간을 계산하지 않습니다.',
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
              ]
              else ...[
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
                    final isHomeRecommendation =
                        recommendedStation == station;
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
              '출발 설정을 불러오지 못했어요.',
              style: TextStyle(color: Colors.white),
            ),
            TextButton(
              onPressed: vm.appointmentLocalSettingsSaving
                  ? null
                  : vm.loadAppointmentLocalSettings,
              child: const Text('다시 시도'),
            ),
          ] else if (recommendedDeparture == null) ...[
            const Text(
              '출발 정보 입력 필요',
              key: Key('departure-information-required'),
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              arrivalAt == null
                  ? '약속 날짜와 도착 시각을 확인해 주세요.'
                  : '예상 이동 시간을 입력하면 계산할 수 있어요.',
              style: const TextStyle(color: Colors.white70),
            ),
          ] else ...[
            Text(
              _formatTime(recommendedDeparture),
              key: const Key('recommended-departure-time'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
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
          if (!vm.appointmentLocalSettingsLoading &&
              vm.appointmentLocalSettingsError == null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$travelTimeLabel + 안전 여유 ${settings.safetyBufferMinutes}분',
                    key: const Key('departure-time-input-summary'),
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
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
          const SizedBox(height: 4),
          const Text(
            '이동 시간은 직접 입력한 값이며 역에서 자동 계산하지 않습니다.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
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
                    content:
                        Text(vm.mutationError ?? '변경 사항을 저장하지 못했어요'),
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
