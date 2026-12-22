import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import '../widgets/state_views.dart';

/// S1 홈 · 약속 모드 — "언제 나가야 하지?"에 한 화면으로 답한다
class AppointmentTab extends StatefulWidget {
  final VoidCallback onEditOrigin;

  /// null 이면 추천 경로 요약(A-5)을 숨긴다 (넓은 화면에서는 오른쪽 패널이 대신 보여줌)
  final void Function(Appointment appointment)? onOpenRoutes;

  const AppointmentTab({
    super.key,
    required this.onEditOrigin,
    this.onOpenRoutes,
  });

  @override
  State<AppointmentTab> createState() => _AppointmentTabState();
}

class _AppointmentTabState extends State<AppointmentTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final vm = context.watch<ScheduleViewModel>();
    return FutureBuilder<List<Appointment>>(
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
        final list = snap.data ?? [];
        if (list.isEmpty) {
          // S5 ③ 빈 상태 (약속 없음)
          return EmptyView(
            icon: Icons.event_note_outlined,
            title: '아직 등록된 약속이 없어요',
            message: '약속을 추가하면 언제 나가야 하는지\n여기에서 알려드려요.',
            actionLabel: '예시 약속으로 둘러보기',
            onAction: vm.loadSampleAppointments,
          );
        }
        return _content(vm, list.first);
      },
    );
  }

  Widget _content(ScheduleViewModel vm, Appointment a) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 24),
      children: [
        _originChip(vm),
        const SizedBox(height: 14),
        _appointmentCard(a),
        const SizedBox(height: 14),
        _departureCountdown(vm, a),
        if (a.prep.isNotEmpty) ...[
          const SizedBox(height: 14),
          _prepTimeline(vm, a),
        ],
        if (widget.onOpenRoutes != null) ...[
          const SizedBox(height: 14),
          _routeSummary(vm, a),
        ],
      ],
    );
  }

  // A-2 출발지 칩 — ActionChip → showModalBottomSheet(S4 출발지 설정)
  Widget _originChip(ScheduleViewModel vm) {
    // P05 출발지가 틀리면 모든 계산이 틀림 → 상단에 항상 노출, 미등록이면 주황으로 경고
    final address = vm.originAddress;
    final missing = address == null;
    final text = missing
        ? '출발지: ${vm.originLabel} · 등록 필요'
        : '출발지: ${vm.originLabel} · ${address.road}';
    return Align(
      alignment: Alignment.centerLeft,
      child: ActionChip(
        avatar: Icon(Icons.place_outlined,
            size: 18, color: missing ? AppColors.urgent : AppColors.primary),
        label: Text(text, style: const TextStyle(fontSize: 13)),
        backgroundColor: missing ? AppColors.urgentTint : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
              color: missing ? AppColors.urgent : const Color(0xFFD5DAE3)),
        ),
        onPressed: widget.onEditOrigin,
      ),
    );
  }

  // 다음 약속 카드 — Card + ListTile 구성
  Widget _appointmentCard(Appointment a) {
    // P02 "저녁 약속"처럼 사용자 언어 · P06 기억 대신 화면에서 확인
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('다음 약속',
              style: TextStyle(fontSize: 12, color: AppColors.subText)),
          const SizedBox(height: 2),
          Text(a.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text('${a.arrivalLabel} 도착 · ${a.place}',
              style: const TextStyle(fontSize: 13, color: AppColors.subText)),
        ],
      ),
    );
  }

  // A-3 출발 카운트다운 — Text(displayLarge) + LinearProgressIndicator
  Widget _departureCountdown(ScheduleViewModel vm, Appointment a) {
    // P01 시스템 상태를 즉시 표시 · P08 화면에서 가장 큰 숫자는 "남은 출발 시간" 하나뿐
    final r = vm.chosenRoute;
    if (r == null && a.recommended.durationMin == 0) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          '실제 출발지 기반 경로와 출발 시각 계산은 지원하지 않습니다.',
          style: TextStyle(color: AppColors.subText),
        ),
      );
    }
    final leaveIn = r?.leaveInMin ?? a.leaveInMin;
    final leaveAt = r?.departAt ?? a.leaveAt;
    final eta = r?.arriveAt ?? a.etaAt;
    final slack = r?.slackMin ?? a.slackMin;
    final urgent = slack <= 0; // 여유 0분 이하 → 주황 (디자인 가이드: 주황은 행동해야 할 때만)

    return Semantics(
      label: '출발까지 $leaveIn분. $leaveAt에 나가면 $eta 도착, 여유 $slack분',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: urgent ? AppColors.urgent : AppColors.primary,
          borderRadius: BorderRadius.circular(20),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '데모 경로 · 선택한 출발지는 반영되지 않아요',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text('출발까지', style: TextStyle(fontSize: 14)),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('$leaveIn',
                      style: Theme.of(context)
                          .textTheme
                          .displayLarge!
                          .copyWith(color: Colors.white)),
                  const SizedBox(width: 6),
                  const Text('분',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: a.progress,
                  minHeight: 8,
                  color: Colors.white,
                  backgroundColor: const Color(0x40FFFFFF),
                ),
              ),
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: leaveAt,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: '에 나가면 $eta 도착 · 여유 $slack분'),
                ]),
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
              if (urgent) ...[
                const SizedBox(height: 6),
                const Text('여유가 없어요 · 제시간에 꼭 출발하세요',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // A-4 준비 알림 타임라인 — Column + CheckboxListTile (PATCH 로 저장)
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
            child: Text('준비 알림',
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
          SizedBox(
            width: 50,
            child: Text(step.time,
                style: TextStyle(
                    fontSize: 13,
                    color: step.isDeparture && !checked
                        ? AppColors.urgent
                        : AppColors.subText,
                    fontWeight:
                        step.isDeparture ? FontWeight.w700 : FontWeight.w400)),
          ),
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

  // A-5 추천 경로 요약 — Card + InkWell → Navigator.push(S2 경로 선택)
  Widget _routeSummary(ScheduleViewModel vm, Appointment a) {
    // P07 바로 출발 가능, 비교는 한 단계 아래에서
    final r = vm.chosenRoute;
    final hasRecommendation = r != null || a.recommended.durationMin > 0;
    final duration = r?.durationMin ?? a.recommended.durationMin;
    final transfers = r?.transfers ?? a.recommended.transfers;
    final walk = r?.walkMin ?? a.recommended.walkMin;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => widget.onOpenRoutes!(a),
        child: Ink(
          decoration: cardBox(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          !hasRecommendation
                              ? '경로 미선택'
                              : '데모 경로 · 출발지 미반영',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.subText)),
                      const SizedBox(height: 2),
                      Text(
                          hasRecommendation
                              ? '$duration분 · 환승 $transfers회 · 도보 $walk분'
                              : '출발 시각은 경로 선택 후 확인할 수 있어요',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                const Text('다른 경로 ›',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
