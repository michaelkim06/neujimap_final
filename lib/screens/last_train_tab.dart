import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import '../widgets/state_views.dart';

/// S3 홈 · 막차 모드 — "몇 시까지 나가야 집에 갈 수 있지?"
class LastTrainTab extends StatefulWidget {
  const LastTrainTab({super.key});

  @override
  State<LastTrainTab> createState() => _LastTrainTabState();
}

class _LastTrainTabState extends State<LastTrainTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final vm = context.watch<ScheduleViewModel>();
    return FutureBuilder<LastTrain?>(
      future: vm.lastTrainFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const LoadingView(message: '막차 시각 확인 중…');
        }
        if (snap.hasError) {
          return ErrorView(
            title: '막차 정보를 불러오지 못했어요',
            onRetry: vm.retryLastTrain,
          );
        }
        final t = snap.data;
        if (t == null) {
          return const EmptyView(
            icon: Icons.nightlight_outlined,
            title: '막차 정보가 없어요',
            message: '출발지(집)를 등록하면\n집 가는 막차 시각을 알려드려요.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 24),
          children: [
            _lastTrainCountdown(t),
            const SizedBox(height: 14),
            _leaveByBanner(t),
            const SizedBox(height: 14),
            _transferTimeline(t),
            const SizedBox(height: 14),
            _fallbacks(t),
            const SizedBox(height: 4),
            _alarmToggle(vm),
          ],
        );
      },
    );
  }

  // ① 막차 카운트다운 — Container(남색) + Text
  Widget _lastTrainCountdown(LastTrain t) {
    // P01 남은 시간 = 가장 큰 숫자 · P04 약속 모드와 같은 위치, 다른 색(남색)으로 모드 혼동 차단
    final h = t.leaveInMin ~/ 60; // 표시용 단위 변환
    final m = t.leaveInMin % 60;
    final big = Theme.of(context)
        .textTheme
        .displayLarge!
        .copyWith(color: Colors.white, fontSize: 56);
    const unit = TextStyle(
        fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white);
    return Semantics(
      label: '집 가는 막차 출발까지 $h시간 $m분',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.night,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('집 가는 막차 출발까지',
                style: TextStyle(fontSize: 14, color: Colors.white)),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (h > 0) ...[
                  Text('$h', style: big),
                  const SizedBox(width: 4),
                  const Text('시간', style: unit),
                  const SizedBox(width: 10),
                ],
                Text('$m', style: big),
                const SizedBox(width: 4),
                const Text('분', style: unit),
              ],
            ),
            const SizedBox(height: 10),
            Text('${t.station} ${t.departAt} 출발 · 마지막 연결 기준',
                style: const TextStyle(fontSize: 13.5, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  // ② 출발 마감 배너 — MaterialBanner 스타일 Container
  Widget _leaveByBanner(LastTrain t) {
    // P05 막차를 놓치기 전에 경고
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.urgentTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.urgentBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.schedule, color: AppColors.urgent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${t.leaveBy}까지',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: ' 지금 있는 곳에서 나가야 막차를 탈 수 있어요'),
              ]),
              style: const TextStyle(fontSize: 14, color: Color(0xFF7A2A08)),
            ),
          ),
        ],
      ),
    );
  }

  // ③ 막차 연결 타임라인 — Column + 커스텀 점·선
  Widget _transferTimeline(LastTrain t) {
    // P02 실제 이동 순서 그대로 · P06 가장 빡빡한 환승(병목)만 주황
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('막차 연결',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          for (var i = 0; i < t.steps.length; i++)
            _timelineRow(t.steps[i], isLast: i == t.steps.length - 1),
        ],
      ),
    );
  }

  Widget _timelineRow(LastTrainStep s, {required bool isLast}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            const SizedBox(height: 5),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isLast ? Colors.white : AppColors.primary,
                border: isLast
                    ? Border.all(color: AppColors.text, width: 2)
                    : null,
              ),
            ),
            if (!isLast) Container(width: 2, height: 28, color: AppColors.line),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Row(
            children: [
              Expanded(
                  child: Text(s.label, style: const TextStyle(fontSize: 13.5))),
              Text(s.time,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: s.tight ? AppColors.urgent : AppColors.text,
                  )),
            ],
          ),
        ),
      ],
    );
  }

  // ④ 놓쳤을 때 대안 — ExpansionTile
  Widget _fallbacks(LastTrain t) {
    // P09 실패해도 다음 행동 제시 · P08 평소엔 접어 둠
    return Container(
      decoration: cardBox(),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: const Text('막차를 놓치면? 심야버스·택시 대안',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        children: [
          for (final f in t.fallbacks)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                dense: true,
                title: Text(f.label,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(f.detail),
              ),
            ),
        ],
      ),
    );
  }

  // ⑤ 막차 알림 토글 — SwitchListTile
  Widget _alarmToggle(ScheduleViewModel vm) {
    // P03 켜고 끄기 자유 (화면 표시만, 실제 알림 X)
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: const Text('출발 30분 · 10분 전 알림', style: TextStyle(fontSize: 14)),
      value: vm.lastTrainAlarmOn,
      activeThumbColor: Colors.white,
      activeTrackColor: AppColors.primary,
      onChanged: vm.setLastTrainAlarm,
    );
  }
}
