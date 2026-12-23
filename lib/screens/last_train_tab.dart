import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';

import '../data/departure_alarm_service.dart';
import '../data/line2_last_train_calculator.dart';
import '../data/line2_service_day_resolver.dart';
import '../schedule_view_model.dart';
import '../theme.dart';

class LastTrainTab extends StatefulWidget {
  final bool honestVersionSelected;
  final bool honestPromptDismissed;
  final ValueChanged<bool> onVersionChanged;
  final VoidCallback onDismissHonestPrompt;
  final DepartureAlarmService? testNotificationService;
  final Future<void> Function(String message)? voiceSpeaker;

  const LastTrainTab({
    super.key,
    required this.honestVersionSelected,
    required this.honestPromptDismissed,
    required this.onVersionChanged,
    required this.onDismissHonestPrompt,
    this.testNotificationService,
    this.voiceSpeaker,
  });

  @override
  State<LastTrainTab> createState() => _LastTrainTabState();
}

class _LastTrainTabState extends State<LastTrainTab>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _walkingController = TextEditingController(text: '10');
  late final Line2ServiceDayResolver _serviceDayResolver;
  String? _weekTag;
  String? _originStation;
  String? _destinationStation;
  bool _originManuallyEdited = false;
  bool _walkingManuallyEdited = false;
  bool _originDefaultedFromHome = false;
  bool _walkingDefaultedFromHome = false;
  String? _appliedSavedHomeSignature;
  TextEditingController? _originStationTextController;
  DateTime _serviceDate = DateUtils.dateOnly(_seoulNow());
  List<String> _stations = const [];
  bool _loadingStations = false;
  bool _calculating = false;
  bool _alarmBusy = false;
  bool _testNotificationBusy = false;
  bool _voiceBusy = false;
  Object? _stationLoadError;
  String? _inputMessage;
  String? _calculationError;
  String? _alarmMessage;
  String? _testNotificationMessage;
  String? _voiceResponse;
  String? _voiceError;
  Line2LastTrainRecommendation? _recommendation;
  Timer? _naggingTimer;
  int _naggingRefusals = 0;

  @override
  void initState() {
    super.initState();
    _serviceDayResolver = Line2ServiceDayResolver();
    _weekTag = _serviceDayResolver.weekTagFor(_serviceDate);
    if (_weekTag != null) {
      _loadingStations = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _weekTag != null) _loadStations(_weekTag!);
      });
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _naggingTimer?.cancel();
    _walkingController.dispose();
    _serviceDayResolver.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(_applySavedHomeDefaults);
    });
  }

  Future<void> _loadServiceDate(DateTime serviceDate) async {
    final weekTag = _serviceDayResolver.weekTagFor(serviceDate);
    final viewModel = context.read<ScheduleViewModel>();
    final shouldCancelAlarm = viewModel.lastTrainAlarmOn;
    setState(() {
      _weekTag = weekTag;
      _stations = const [];
      _loadingStations = false;
      _originStation = null;
      _originStationTextController?.clear();
      _originDefaultedFromHome = false;
      if (_walkingDefaultedFromHome && !_walkingManuallyEdited) {
        _walkingController.text = '10';
      }
      _walkingDefaultedFromHome = false;
      _appliedSavedHomeSignature = null;
      _destinationStation = null;
      _stationLoadError = null;
      _inputMessage = null;
      _calculationError = null;
      _alarmMessage = null;
      _recommendation = null;
    });
    if (shouldCancelAlarm) unawaited(_cancelStaleAlarm(viewModel));
    if (weekTag != null) await _loadStations(weekTag);
  }

  Future<void> _loadStations(String weekTag) async {
    setState(() {
      _loadingStations = true;
      _stationLoadError = null;
    });
    try {
      final viewModel = context.read<ScheduleViewModel>();
      final records = await viewModel.fetchLine2Timetable(weekTag);
      await viewModel.appointmentLocalSettingsReady;
      final stations =
          records.map((record) => record.stationName).toSet().toList()..sort();
      if (!mounted || _weekTag != weekTag) return;
      setState(() {
        _stations = stations;
        _loadingStations = false;
      });
      _applySavedHomeDefaults();
    } catch (error) {
      if (!mounted || _weekTag != weekTag) return;
      setState(() {
        _stationLoadError = error;
        _loadingStations = false;
      });
    }
  }

  Future<void> _selectServiceDate() async {
    final seoulNow = _seoulNow();
    final today = DateTime(seoulNow.year, seoulNow.month, seoulNow.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final initialDate = _serviceDate.isBefore(yesterday)
        ? yesterday
        : _serviceDate.isAfter(today)
            ? today
            : _serviceDate;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: yesterday,
      lastDate: today,
      helpText: '운행 기준 날짜 선택',
    );
    if (date == null || !mounted) return;
    _serviceDate = DateUtils.dateOnly(date);
    await _loadServiceDate(_serviceDate);
  }

  void _clearCalculationState() {
    _recommendation = null;
    _inputMessage = null;
    _calculationError = null;
  }

  void _updateInputs(VoidCallback update) {
    final viewModel = context.read<ScheduleViewModel>();
    final shouldCancelAlarm = viewModel.lastTrainAlarmOn;
    setState(() {
      update();
      _clearCalculationState();
      _alarmMessage = null;
    });
    if (shouldCancelAlarm) unawaited(_cancelStaleAlarm(viewModel));
  }

  void _applySavedHomeDefaults() {
    final viewModel = context.read<ScheduleViewModel>();
    if (viewModel.appointmentLocalSettingsLoading ||
        _stations.isEmpty ||
        _recommendation != null) {
      return;
    }

    final home = viewModel.savedHome;
    final signature = home == null
        ? null
        : '${home.label}|${home.line2StationName}|${home.walkingMinutes}';
    if (signature == _appliedSavedHomeSignature) return;

    if (_originDefaultedFromHome && !_originManuallyEdited) {
      _originStation = null;
      _originStationTextController?.clear();
    }
    if (_walkingDefaultedFromHome && !_walkingManuallyEdited) {
      _walkingController.text = '10';
    }
    _originDefaultedFromHome = false;
    _walkingDefaultedFromHome = false;
    _appliedSavedHomeSignature = signature;

    final station = home?.line2StationName;
    if (home == null ||
        station == null ||
        !_stations.contains(station) ||
        station == _destinationStation ||
        _originManuallyEdited) {
      return;
    }

    _originStation = station;
    final controller = _originStationTextController;
    if (controller != null && controller.text != station) {
      controller.value = TextEditingValue(
        text: station,
        selection: TextSelection.collapsed(offset: station.length),
      );
    }
    _originDefaultedFromHome = true;
    if (home.walkingMinutes != null && !_walkingManuallyEdited) {
      _walkingController.text = home.walkingMinutes.toString();
      _walkingDefaultedFromHome = true;
    }
  }

  Future<void> _cancelStaleAlarm(ScheduleViewModel viewModel) async {
    await _cancelAlarm(viewModel, showFeedback: true);
  }

  Future<bool> _cancelAlarm(
    ScheduleViewModel viewModel, {
    required bool showFeedback,
  }) async {
    if (_alarmBusy) return false;
    setState(() => _alarmBusy = true);
    try {
      await viewModel.cancelLastTrainAlarm();
      if (mounted && showFeedback) _showAlarmFeedback('출발 알람을 취소했습니다.');
      return true;
    } catch (error) {
      if (mounted) {
        setState(() => _alarmMessage = '알람을 취소하지 못했어요: $error');
      }
      return false;
    } finally {
      if (mounted) setState(() => _alarmBusy = false);
    }
  }

  Future<void> _toggleAlarm(bool enabled) async {
    if (_alarmBusy) return;
    final viewModel = context.read<ScheduleViewModel>();
    if (!enabled) {
      await _cancelAlarm(viewModel, showFeedback: true);
      return;
    }

    final recommendation = _recommendation;
    if (recommendation == null) return;
    setState(() {
      _alarmBusy = true;
      _alarmMessage = null;
    });
    try {
      await viewModel.scheduleLastTrainAlarm(
        recommendedLeaveAt: recommendation.recommendedLeaveAt,
        originStation: recommendation.originRecord.stationName,
        destinationStation: recommendation.destinationRecord.stationName,
      );
      if (mounted) _showAlarmFeedback('권장 출발 시각에 알람을 설정했습니다.');
    } catch (error) {
      if (mounted) {
        final message = error is DepartureAlarmException
            ? error.message
            : '알람을 설정하지 못했어요: $error';
        setState(() => _alarmMessage = message);
      }
    } finally {
      if (mounted) setState(() => _alarmBusy = false);
    }
  }

  Future<void> _scheduleTestNotification() async {
    if (_testNotificationBusy) return;
    setState(() {
      _testNotificationBusy = true;
      _testNotificationMessage = null;
    });
    try {
      final service =
          widget.testNotificationService ?? AndroidLocalDepartureAlarmService();
      await service.scheduleTestNotification();
      if (!mounted) return;
      setState(() {
        _testNotificationMessage = '테스트 알림을 10초 후 예약했습니다. 실제 출발 알람과는 별도입니다.';
      });
    } on DepartureAlarmException catch (error) {
      if (mounted) {
        setState(
          () => _testNotificationMessage = '테스트 알림 실패: ${error.message}',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _testNotificationMessage = '테스트 알림 실패: 예약하지 못했습니다: $error',
        );
      }
    } finally {
      if (mounted) setState(() => _testNotificationBusy = false);
    }
  }

  Future<void> _answerLastTrainQuestion() async {
    final recommendation = _recommendation;
    if (recommendation == null || _voiceBusy) return;

    final response = buildLastTrainVoiceResponse(
      trainDepartureAt: recommendation.trainDepartureAt,
      recommendedLeaveAt: recommendation.recommendedLeaveAt,
      now: _seoulNow(),
    );
    setState(() {
      _voiceBusy = true;
      _voiceResponse = response;
      _voiceError = null;
    });

    try {
      final speaker = widget.voiceSpeaker;
      if (speaker != null) {
        await speaker(response);
      } else {
        final tts = FlutterTts();
        await tts.setLanguage('ko-KR');
        await tts.speak(response);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _voiceError = '음성 안내를 재생하지 못했습니다: $error');
      }
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  void _showAlarmFeedback(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _calculate() async {
    final viewModel = context.read<ScheduleViewModel>();
    if (viewModel.lastTrainAlarmOn &&
        !await _cancelAlarm(viewModel, showFeedback: true)) {
      return;
    }
    setState(() {
      _inputMessage = null;
      _calculationError = null;
      _alarmMessage = null;
      _recommendation = null;
    });
    if (_weekTag == null) {
      setState(() => _inputMessage = _unsupportedScheduleMessage);
      return;
    }
    if (_loadingStations) return;
    if (_stationLoadError != null) return;
    if (!_formKey.currentState!.validate()) return;
    if (_originStation == null || _destinationStation == null) {
      setState(() => _inputMessage = '역 이름을 입력한 뒤 목록에서 선택해 주세요.');
      return;
    }
    if (_originStation == _destinationStation) {
      setState(() => _inputMessage = '출발역과 도착역을 다르게 선택해 주세요.');
      return;
    }

    final walkingMinutes = int.parse(_walkingController.text);
    final serviceDayStart =
        DateTime.utc(_serviceDate.year, _serviceDate.month, _serviceDate.day);
    setState(() => _calculating = true);
    try {
      final recommendation = await viewModel.calculateLine2LastTrain(
        originStation: _originStation!,
        destinationStation: _destinationStation!,
        weekTag: _weekTag!,
        walkingMinutes: walkingMinutes,
        serviceDayStart: serviceDayStart,
        now: _seoulNow(),
      );
      if (!mounted) return;
      setState(() {
        _recommendation = recommendation;
        if (recommendation == null) {
          _inputMessage = '선택한 날짜와 운행일 분류에서 두 역을 직접 연결하는 이용 가능한 열차를 찾지 못했어요.';
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _calculationError = '시간표 계산에 실패했어요: $error');
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    context.watch<ScheduleViewModel>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 16, Gap.screen, 24),
      children: [
        Text('2호선 막차 찾기', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        const Text(
          '서울교통공사 운행시각표로 목적지까지 실제 운행하는 막차를 확인해요.',
          style: TextStyle(color: AppColors.subText),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _alarmBusy ? null : _selectServiceDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text('운행 기준 날짜: ${_formatDate(_serviceDate)}'),
        ),
        const SizedBox(height: 4),
        const Text(
          '자정 이후 열차를 찾을 때는 운행이 시작된 전날을 선택하세요.',
          style: TextStyle(fontSize: 12, color: AppColors.subText),
        ),
        const SizedBox(height: 16),
        if (_weekTag == null)
          _unsupportedScheduleView()
        else if (_weekTag == 'DAY')
          const Text('평일 시간표를 사용합니다.',
              style: TextStyle(color: AppColors.subText))
        else
          const Text('토요일 시간표를 사용합니다.',
              style: TextStyle(color: AppColors.subText)),
        const SizedBox(height: 12),
        if (_weekTag == null)
          const SizedBox.shrink()
        else if (_loadingStations)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          )
        else if (_stationLoadError != null)
          _loadErrorView()
        else if (_stations.isNotEmpty) ...[
          _stationField(
            key: 'line2-origin-station-$_weekTag',
            label: '출발역',
            selectedStation: _originStation,
            onChanged: (value) => _updateInputs(() {
              _originManuallyEdited = true;
              _originStation = value;
            }),
          ),
          const SizedBox(height: 12),
          _stationField(
            key: 'line2-destination-station-$_weekTag',
            label: '도착역',
            selectedStation: _destinationStation,
            onChanged: (value) => _updateInputs(() {
              _destinationStation = value;
            }),
          ),
        ] else
          const Text(
            '선택한 날짜의 역 목록을 불러올 수 없습니다.',
            style: TextStyle(color: AppColors.subText),
          ),
        const SizedBox(height: 12),
        Form(
          key: _formKey,
          child: TextFormField(
            controller: _walkingController,
            key: const Key('line2-walking-minutes-field'),
            enabled: !_alarmBusy,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: '출발역까지 걷는 시간 (분)',
              hintText: '예: 10',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return '걷는 시간을 입력해 주세요.';
              if (int.tryParse(value) == null) return '분 단위 숫자를 입력해 주세요.';
              return null;
            },
            onChanged: (_) => _updateInputs(() {
              _walkingManuallyEdited = true;
            }),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '계산에는 기본 안전 여유 5분이 포함됩니다.',
          style: TextStyle(fontSize: 12, color: AppColors.subText),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _weekTag == null ||
                  _calculating ||
                  _alarmBusy ||
                  _loadingStations ||
                  _stationLoadError != null
              ? null
              : _calculate,
          icon: _calculating
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.search),
          label: Text(_calculating ? '시간표 확인 중…' : '막차 확인'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.night,
          ),
        ),
        if (_inputMessage != null) ...[
          const SizedBox(height: 12),
          _messageCard(_inputMessage!),
        ],
        if (_calculationError != null) ...[
          const SizedBox(height: 12),
          _messageCard(_calculationError!, isError: true),
        ],
        if (_alarmMessage != null) ...[
          const SizedBox(height: 12),
          _messageCard(_alarmMessage!, isError: true),
          if (context.watch<ScheduleViewModel>().lastTrainAlarmOn &&
              _recommendation == null)
            TextButton(
              onPressed: _alarmBusy
                  ? null
                  : () => _cancelAlarm(
                        context.read<ScheduleViewModel>(),
                        showFeedback: true,
                      ),
              child: const Text('기존 출발 알람 취소 재시도'),
            ),
        ],
        if (_recommendation != null) ...[
          const SizedBox(height: 16),
          _recommendationCard(_recommendation!),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  key: const Key('dark-pattern-button-dark'),
                  onPressed: () => _startNaggingExperience(honest: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  child: const Text('다크패턴 체험 (×)'),
                ),
                OutlinedButton(
                  key: const Key('dark-pattern-button-honest'),
                  onPressed: () => _startNaggingExperience(honest: true),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  child: const Text('정직한 버전 체험 (○)'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _startNaggingExperience({required bool honest}) {
    _naggingTimer?.cancel();
    unawaited(_showNaggingPrompt(honest: honest));
  }

  Future<void> _showNaggingPrompt({required bool honest}) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: const Text('교육용 시뮬레이션'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '막차 알람을 설정하시겠어요?',
              key: Key('dark-pattern-request'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('simulated-alarm-button'),
              onPressed: () => _showNaggingSimulationNotice(dialogContext),
              child: const Text('알람 설정'),
            ),
            OutlinedButton(
              key: const Key('simulated-refusal-button'),
              onPressed: () => _refuseNaggingPrompt(
                dialogContext,
                honest: honest,
              ),
              child: const Text('괜찮아요'),
            ),
            TextButton(
              key: const Key('end-nagging-experience-dialog'),
              onPressed: () {
                _cancelNaggingRepeat();
                Navigator.pop(dialogContext);
              },
              child: const Text('체험 종료'),
            ),
          ],
        ),
      ),
    );
  }

  void _refuseNaggingPrompt(
    BuildContext dialogContext, {
    required bool honest,
  }) {
    Navigator.pop(dialogContext);
    if (honest) {
      widget.onDismissHonestPrompt();
      return;
    }

    _naggingRefusals++;
    if (_naggingRefusals >= 3) return;

    _naggingTimer = Timer(const Duration(seconds: 2), () {
      _naggingTimer = null;
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      unawaited(_showNaggingPrompt(honest: false));
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('2초 후 다시 표시됩니다.'),
          duration: const Duration(seconds: 2),
          action: SnackBarAction(
            key: const Key('end-nagging-experience'),
            label: '체험 종료',
            onPressed: _cancelNaggingRepeat,
          ),
        ),
      );
  }

  void _cancelNaggingRepeat() {
    _naggingTimer?.cancel();
    _naggingTimer = null;
  }

  void _showNaggingSimulationNotice(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('교육용 시뮬레이션입니다. 실제 알람은 설정되지 않았어요.'),
        ),
      );
  }

  static const _unsupportedScheduleMessage =
      '일요일·공휴일 또는 공휴일 정보가 검증되지 않은 날짜는 시간표 분류를 확인할 수 없어 막차 계산을 지원하지 않습니다. 평일이나 토요일 날짜를 선택해 주세요.';

  Widget _unsupportedScheduleView() => Container(
        padding: const EdgeInsets.all(14),
        decoration: cardBox(border: AppColors.urgentBorder),
        child: const Text(_unsupportedScheduleMessage),
      );

  Widget _stationField({
    required String key,
    required String label,
    required String? selectedStation,
    required ValueChanged<String?> onChanged,
  }) {
    return Autocomplete<String>(
      key: ValueKey(key),
      initialValue: TextEditingValue(text: selectedStation ?? ''),
      optionsBuilder: (value) {
        final query = value.text.trim();
        if (query.isEmpty) return _stations;
        return _stations.where((station) => station.contains(query));
      },
      onSelected: (station) => onChanged(station),
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        if (label == '출발역') _originStationTextController = controller;
        return TextField(
          key: ValueKey('$key-field'),
          controller: controller,
          focusNode: focusNode,
          enabled: !_alarmBusy,
          decoration: InputDecoration(
            labelText: label,
            hintText: '역 이름 검색 후 목록에서 선택',
            border: const OutlineInputBorder(),
            suffixIcon: const Icon(Icons.train_outlined),
          ),
          onChanged: (_) => onChanged(null),
        );
      },
    );
  }

  Widget _loadErrorView() => Container(
        padding: const EdgeInsets.all(14),
        decoration: cardBox(border: AppColors.urgentBorder),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Line 2 시간표를 불러오지 못했습니다.',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('오류: $_stationLoadError',
                style: const TextStyle(fontSize: 12, color: AppColors.subText)),
            TextButton(
              onPressed:
                  _weekTag == null ? null : () => _loadStations(_weekTag!),
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );

  Widget _messageCard(String message, {bool isError = false}) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isError ? AppColors.urgentTint : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isError ? AppColors.urgentBorder : AppColors.line,
          ),
        ),
        child: Text(message),
      );

  Widget _recommendationCard(Line2LastTrainRecommendation recommendation) {
    final serviceStart =
        DateTime.utc(_serviceDate.year, _serviceDate.month, _serviceDate.day);
    final alarmOn = context.watch<ScheduleViewModel>().lastTrainAlarmOn;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.night,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '목적지까지 확인된 막차',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _resultRow(
            '출발',
            '${recommendation.originRecord.stationName} '
                '${_formatTime(recommendation.trainDepartureAt, serviceStart)}',
          ),
          _resultRow(
            '도착',
            '${recommendation.destinationRecord.stationName} '
                '${_formatTime(recommendation.destinationArrivalAt, serviceStart)}',
          ),
          const Divider(color: Colors.white30, height: 24),
          _resultRow(
            '권장 출발 시각',
            _formatTime(recommendation.recommendedLeaveAt, serviceStart),
            emphasize: true,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Checkbox(
                value: alarmOn,
                onChanged:
                    _alarmBusy ? null : (value) => _toggleAlarm(value ?? false),
                activeColor: Colors.white,
                checkColor: AppColors.night,
                side: const BorderSide(color: Colors.white70),
              ),
              const Text(
                '알람 설정',
                style: TextStyle(color: Colors.white),
              ),
              if (_alarmBusy) ...[
                const SizedBox(width: 8),
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
          TextButton.icon(
            key: const Key('ask-last-train-voice-button'),
            onPressed: _voiceBusy ? null : _answerLastTrainQuestion,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: EdgeInsets.zero,
            ),
            icon: _voiceBusy
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.record_voice_over_outlined, size: 18),
            label: const Text('막차까지 몇 분 남았어?'),
          ),
          if (_voiceResponse != null)
            Text(
              _voiceResponse!,
              key: const Key('last-train-voice-response'),
              style: const TextStyle(color: Colors.white),
            ),
          if (_voiceError != null)
            Text(
              _voiceError!,
              key: const Key('last-train-voice-error'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          if (kDebugMode) ...[
            TextButton.icon(
              key: const Key('test-notification-button'),
              onPressed:
                  _testNotificationBusy ? null : _scheduleTestNotification,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
              ),
              icon: _testNotificationBusy
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('테스트 알림 (10초 후)'),
            ),
            if (_testNotificationMessage != null)
              Text(
                _testNotificationMessage!,
                key: const Key('test-notification-message'),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
          ],
          Text(
            '열차 ${recommendation.originRecord.trainNumber} · '
            '${_weekTag == 'DAY' ? '평일' : '토요일'} 시간표 · '
            '걷는 시간과 안전 여유 5분 포함',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _resultRow(String label, String value, {bool emphasize = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: emphasize ? 17 : 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

  String _formatDate(DateTime date) =>
      '${date.year}년 ${date.month}월 ${date.day}일';

  String _formatTime(DateTime time, DateTime serviceStart) {
    final timeDate = DateTime.utc(time.year, time.month, time.day);
    final serviceDate =
        DateTime.utc(serviceStart.year, serviceStart.month, serviceStart.day);
    final dayOffset = timeDate.difference(serviceDate).inDays;
    final clock =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    final dayLabel = dayOffset > 0
        ? ' (다음 날)'
        : dayOffset < 0
            ? ' (전날)'
            : '';
    return '$clock$dayLabel';
  }
}

DateTime _seoulNow() => DateTime.now().toUtc().add(const Duration(hours: 9));

String buildLastTrainVoiceResponse({
  required DateTime trainDepartureAt,
  required DateTime recommendedLeaveAt,
  required DateTime now,
}) {
  int minutesUntil(DateTime time) {
    final milliseconds = time.difference(now).inMilliseconds;
    return milliseconds <= 0 ? 0 : (milliseconds + 59999) ~/ 60000;
  }

  final trainMinutes = minutesUntil(trainDepartureAt);
  if (trainMinutes == 0) {
    return '막차 출발 시각이 지났어요. 다음 운행 시간표를 확인해 주세요.';
  }

  final leaveMinutes = minutesUntil(recommendedLeaveAt);
  if (leaveMinutes == 0) {
    return '막차까지 $trainMinutes분 남았어요. '
        '권장 출발 시각이 지났으니 지금 바로 출발하세요.';
  }

  return '막차까지 $trainMinutes분 남았어요. $leaveMinutes분 안에 출발하세요.';
}
