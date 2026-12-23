import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/appointment_departure_calculator.dart';
import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import '../widgets/state_views.dart';
import 'appointment_departure_settings_dialog.dart';

/// S1 홈 · 약속 모드 — "언제 나가야 하지?"에 한 화면으로 답한다
class AppointmentTab extends StatefulWidget {
  final void Function(Appointment appointment)? onOpenDemoRoutes;
  final VoidCallback onAddAppointment;

  const AppointmentTab({
    super.key,
    required this.onAddAppointment,
    this.onOpenDemoRoutes,
  });

  @override
  State<AppointmentTab> createState() => _AppointmentTabState();
}

class _AppointmentTabState extends State<AppointmentTab>
    with AutomaticKeepAliveClientMixin {
  late DateTime _now;
  Timer? _countdownTimer;
  String? _selectedAppointmentId;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _countdownTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final vm = context.watch<ScheduleViewModel>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 10, Gap.screen, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: Tooltip(
              message: '약속 추가',
              child: FilledButton.icon(
                key: const Key('add-appointment-button'),
                onPressed: vm.isSaving ? null : widget.onAddAppointment,
                icon: const Icon(Icons.add),
                label: const Text('약속 추가'),
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Appointment>>(
            future: vm.appointmentsFuture,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingView(message: '출발 시각 계산 중…');
              }
              if (snap.hasError) {
                return ErrorView(
                  title: '약속 정보를 불러오지 못했어요',
                  onRetry: vm.retryAppointments,
                );
              }
              final upcoming = sortUpcomingAppointments(
                snap.data ?? const [],
                now: _now,
              );
              return _content(vm, upcoming);
            },
          ),
        ),
      ],
    );
  }

  Widget _content(ScheduleViewModel vm, List<Appointment> upcoming) {
    Appointment? selected;
    for (final appointment in upcoming) {
      if (appointment.id == _selectedAppointmentId) {
        selected = appointment;
        break;
      }
    }
    selected ??= upcoming.isEmpty ? null : upcoming.first;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 24),
      children: [
        _upcomingAppointments(upcoming),
        if (selected == null)
          _noUpcomingAppointments()
        else ...[
          const SizedBox(height: 12),
          _appointmentCard(selected),
          const SizedBox(height: 10),
          _departureCalculationCard(vm, selected),
          if (selected.prep.isNotEmpty) ...[
            const SizedBox(height: 10),
            _prepTimeline(vm, selected),
          ],
          if (widget.onOpenDemoRoutes != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => widget.onOpenDemoRoutes!(selected!),
                icon: const Icon(Icons.route_outlined, size: 18),
                label: const Text('데모 경로 보기'),
              ),
            ),
        ],
      ],
    );
  }

  Widget _upcomingAppointments(List<Appointment> upcoming) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '다가오는 약속',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            Text(
              '${upcoming.length}',
              style: const TextStyle(fontSize: 12, color: AppColors.subText),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (upcoming.isNotEmpty)
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: upcoming.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final appointment = upcoming[index];
                final selected = appointment.id == _selectedAppointmentId ||
                    (_selectedAppointmentId == null && index == 0);
                final arrivalAt = appointmentArrivalDateTime(appointment)!;
                return SizedBox(
                  width: 184,
                  child: Material(
                    color: selected ? AppColors.primaryTint : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: Key('appointment-option-${appointment.id}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(
                        () => _selectedAppointmentId = appointment.id,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                selected ? AppColors.primary : AppColors.line,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appointment.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${arrivalAt.month}/${arrivalAt.day} '
                              '${_twoDigits(arrivalAt.hour)}:'
                              '${_twoDigits(arrivalAt.minute)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.subText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _noUpcomingAppointments() => Container(
        key: const Key('no-upcoming-appointments'),
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: cardBox(),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '예정된 약속이 없어요',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 4),
            Text(
              '날짜와 도착 시각이 있는 미래 약속을 추가하면 출발 시각을 계산할 수 있어요.',
              style: TextStyle(fontSize: 13, color: AppColors.subText),
            ),
          ],
        ),
      );

  Widget _appointmentCard(Appointment a) {
    return Container(
      key: const Key('selected-appointment-details'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('선택한 약속',
              style: TextStyle(fontSize: 12, color: AppColors.subText)),
          const SizedBox(height: 2),
          Text(a.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            '${a.arrivalLabel} 도착',
            style: const TextStyle(fontSize: 13, color: AppColors.subText),
          ),
          Text(
            a.place,
            style: const TextStyle(fontSize: 13, color: AppColors.subText),
          ),
        ],
      ),
    );
  }

  Widget _departureCalculationCard(ScheduleViewModel vm, Appointment a) {
    final settings = vm.appointmentDepartureSettings;
    final arrivalAt = appointmentArrivalDateTime(a);
    final recommendedDeparture = calculateRecommendedDepartureTime(
      appointmentArrivalAt: arrivalAt,
      expectedTravelMinutes: settings.expectedTravelMinutes,
      safetyBufferMinutes: settings.safetyBufferMinutes,
    );

    return Container(
      key: const Key('departure-calculation-card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.night,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '권장 출발 시각',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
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
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              arrivalAt == null
                  ? '약속 날짜와 도착 시각, 예상 이동 시간을 확인해 주세요.'
                  : '예상 이동 시간을 입력하면 계산할 수 있어요.',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ] else ...[
            if (settings.originLabel.isNotEmpty)
              Text(
                '출발지: ${settings.originLabel}',
                style: const TextStyle(color: Colors.white70),
              ),
            Text(
              _formatDateTime(recommendedDeparture),
              key: const Key('recommended-departure-time'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              _countdownLabel(recommendedDeparture.difference(_now)),
              key: const Key('departure-countdown'),
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              '이동 ${settings.expectedTravelMinutes}분 + 안전 여유 ${settings.safetyBufferMinutes}분',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          const SizedBox(height: 6),
          const Text(
            '주소로 이동 시간을 계산하지 않아요.',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton(
                onPressed: vm.appointmentLocalSettingsLoading ||
                        vm.appointmentLocalSettingsSaving
                    ? null
                    : () => _editDepartureSettings(),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(
                  settings.expectedTravelMinutes == null
                      ? '출발 정보 입력'
                      : '출발 정보 수정',
                ),
              ),
              if (vm.savedHome != null)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: vm.appointmentLocalSettingsSaving
                      ? null
                      : () => _selectSavedHome(vm),
                  child: const Text('내 집 사용'),
                ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: vm.appointmentLocalSettingsSaving
                    ? null
                    : () => _editSavedHome(),
                child: Text(vm.savedHome == null ? '내 집 등록' : '내 집 수정'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editDepartureSettings() => showDialog<void>(
        context: context,
        builder: (_) => const AppointmentDepartureSettingsDialog(),
      );

  Future<void> _editSavedHome() => showDialog<void>(
        context: context,
        builder: (_) => const SavedHomeProfileDialog(),
      );

  Future<void> _selectSavedHome(ScheduleViewModel vm) async {
    try {
      await vm.selectSavedHome();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('내 집을 출발지 표시명으로 선택했어요. 이동 시간은 직접 입력해야 합니다.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('내 집을 선택하지 못했어요: $error')),
        );
      }
    }
  }

  String _formatDateTime(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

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

  // 준비 체크리스트 — 완료 상태는 기존 PATCH 흐름으로 저장
  Widget _prepTimeline(ScheduleViewModel vm, Appointment a) {
    // P01 진행 위치가 보임 · P06 다음 할 일을 외울 필요 없음
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 16, 6),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 8, bottom: 2),
            child: Text('준비 체크리스트',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          for (var i = 0; i < a.prep.length; i++) _prepRow(vm, a, i),
        ],
      ),
    );
  }

  Widget _prepRow(ScheduleViewModel vm, Appointment a, int i) {
    final step = a.prep[i];
    final checked = step.done;
    final color = checked
        ? AppColors.faint
        : (step.isDeparture ? AppColors.urgent : AppColors.text);
    return Material(
      type: MaterialType.transparency,
      child: CheckboxListTile(
        value: checked,
        onChanged: vm.isSaving
            ? null
            : (v) async {
                final ok = await vm.togglePrepStep(a, i, v ?? false);
                if (!ok && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(vm.mutationError ?? '변경 사항을 저장하지 못했어요'),
                    ),
                  );
                }
              },
        controlAffinity: ListTileControlAffinity.leading,
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: EdgeInsets.zero,
        activeColor: AppColors.primary,
        side: BorderSide(
            color: step.isDeparture ? AppColors.urgent : AppColors.primary,
            width: 2),
        title: Row(
          children: [
            Expanded(
              child: Text(step.label,
                  style: TextStyle(
                    fontSize: 14,
                    color: color,
                    fontWeight:
                        step.isDeparture ? FontWeight.w700 : FontWeight.w500,
                    decoration: checked ? TextDecoration.lineThrough : null,
                  )),
            ),
          ],
        ),
      ),
    );
  }

  String _twoDigits(int value) => value.toString().padLeft(2, '0');
}
