import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import '../widgets/state_views.dart';

/// S2 경로 선택 (폰) — S1 추천 경로 요약에서 Navigator.push 로 진입
class RouteListScreen extends StatelessWidget {
  final Appointment appointment;

  const RouteListScreen({
    super.key,
    required this.appointment,
  });

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScheduleViewModel>();
    return Scaffold(
      // P03 뒤로가기(AppBar back)로 언제든 취소
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            const Hero(
              tag: neujimapBrandHeroTag,
              child: Icon(
                Icons.train,
                color: AppColors.night,
                size: 24,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '경로 선택',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${appointment.place} · ${appointment.arrivalLabel} 도착 · 데모 경로',
                    style:
                        const TextStyle(fontSize: 12, color: AppColors.subText),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: RouteListPane(
        appointmentId: appointment.id,
        selectedId: vm.chosenRoute?.id,
        showHeader: false,
        onConfirmed: (route) async {
          final ok = await vm.selectRoute(appointment, route);
          if (!context.mounted) return;
          if (!ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(vm.mutationError ?? '경로 변경을 저장하지 못했어요'),
              ),
            );
            return;
          }
          Navigator.pop(context, route);
        },
      ),
    );
  }
}

/// 경로 선택 본문 — 폰(S2)과 넓은 화면 오른쪽 패널(S6)이 같은 위젯을 재사용
class RouteListPane extends StatefulWidget {
  final String appointmentId;
  final String? selectedId;
  final bool showHeader;
  final ValueChanged<RouteOption> onConfirmed;

  const RouteListPane({
    super.key,
    required this.appointmentId,
    required this.onConfirmed,
    this.selectedId,
    this.showHeader = true,
  });

  @override
  State<RouteListPane> createState() => _RouteListPaneState();
}

class _RouteListPaneState extends State<RouteListPane> {
  // STATE: 선택된 정렬 기준 → 정렬 기준 칩(①) · 경로 카드 목록(③) (화면 안 setState)
  RouteSort _sort = RouteSort.fastest;
  // STATE: 카드에서 고른 경로 → 경로 카드 목록(③) 테두리 · 경로 확정 버튼(④)
  String? _selectedId;
  late Future<List<RouteOption>> _future;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedId;
    _load();
  }

  @override
  void didUpdateWidget(covariant RouteListPane old) {
    super.didUpdateWidget(old);
    if (old.appointmentId != widget.appointmentId) {
      _selectedId = null;
      _load();
    }
  }

  // GET /routes?appointmentId=..&_sort=.. — 정렬은 json-server 가 한다
  void _load() => _future = context
      .read<ScheduleViewModel>()
      .fetchRoutes(widget.appointmentId, _sort);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showHeader)
          const Padding(
            padding: EdgeInsets.fromLTRB(Gap.screen, 20, Gap.screen, 0),
            child: Text('경로 선택',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 8, Gap.screen, 0),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.urgentTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              '데모 경로입니다. 선택한 출발지와 무관하며 실제 이동 시간으로 사용할 수 없습니다.',
              style: TextStyle(fontSize: 12, color: AppColors.text),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 14, Gap.screen, 0),
          child: _sortChips(),
        ),
        Expanded(
          child: FutureBuilder<List<RouteOption>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const LoadingView(message: '경로를 불러오는 중…');
              }
              if (snap.hasError) {
                return ErrorView(
                  title: '경로 정보를 불러오지 못했어요',
                  onRetry: () => setState(_load),
                );
              }
              final routes = snap.data ?? [];
              if (routes.isEmpty) {
                return const EmptyView(
                  icon: Icons.alt_route,
                  title: '조건에 맞는 경로가 없어요',
                  message: '다른 정렬 기준을 골라 보세요.',
                );
              }
              return _routeList(routes);
            },
          ),
        ),
      ],
    );
  }

  // ① 정렬 기준 칩 — Wrap of ChoiceChip
  Widget _sortChips() {
    // P03 P07 사용자가 기준을 직접 고른다 (리뷰 ★5 · 25/5/20 요청 반영)
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in RouteSort.values)
          ChoiceChip(
            label: Text(s.label),
            selected: _sort == s,
            showCheckmark: false,
            selectedColor: AppColors.text,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: _sort == s ? FontWeight.w700 : FontWeight.w400,
              color: _sort == s ? Colors.white : AppColors.text,
            ),
            shape: StadiumBorder(
              side: BorderSide(
                  color: _sort == s ? AppColors.text : const Color(0xFFD5DAE3)),
            ),
            onSelected: (_) => setState(() {
              _sort = s;
              _load();
            }),
          ),
      ],
    );
  }

  Widget _routeList(List<RouteOption> routes) {
    final selected = routes.firstWhere(
      (r) => r.id == _selectedId,
      orElse: () => routes.first,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ② 정렬 설명 줄 — P01 P10 기준의 의미를 한 문장으로
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text('${_sort.description} 보여줘요 · ${routes.length}개 경로',
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.subText)),
          ),
        ),
        // ③ 경로 카드 목록 — ListView.builder + Card
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 12),
            itemCount: routes.length,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: RouteCard(
                route: routes[i],
                selected: routes[i].id == selected.id,
                onTap: () => setState(() => _selectedId = routes[i].id),
              ),
            ),
          ),
        ),
        // ④ 경로 확정 버튼 — FilledButton → showDialog → Navigator.pop
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.screen, 4, Gap.screen, 16),
            child: FilledButton(
              onPressed: () => _confirm(selected),
              child: const Text('이 경로로 출발 알림 받기'),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirm(RouteOption r) async {
    // P05 잘못 누름 방지 확인 · P03 취소 가능
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('이 경로로 출발 알림을 받을까요?'),
        content: Text(
            '${r.departAt} 출발 → ${r.arriveAt} 도착 · ${r.durationMin}분\n데모라서 실제 알림은 울리지 않아요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('확인'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) widget.onConfirmed(r);
  }
}

/// 경로 카드 — 소요 시간(가장 큼) → 출발·도착 → 구간 막대 → 도보·환승 (모든 카드 같은 순서)
class RouteCard extends StatelessWidget {
  final RouteOption route;
  final bool selected;
  final VoidCallback onTap;

  const RouteCard({
    super.key,
    required this.route,
    required this.selected,
    required this.onTap,
  });

  // 구간 막대 색: 도보 회색 · 지하철 파랑 · 버스 주황 (밝기도 달라 색약 구분 가능)
  static Color _segmentColor(String type) {
    switch (type) {
      case 'subway':
        return AppColors.primary;
      case 'bus':
        return AppColors.urgent;
      default:
        return AppColors.walk;
    }
  }

  @override
  Widget build(BuildContext context) {
    // P04 일관된 배치 · P08 숫자 우선
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            decoration: cardBox(
              border: selected ? AppColors.primary : AppColors.line,
              width: selected ? 2 : 1,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${route.durationMin}분',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w900)),
                      const Spacer(),
                      if (selected)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primaryTint,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('선택됨',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${route.departAt} 출발 → ${route.arriveAt} 도착',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.subText)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          for (final s in route.segments)
                            Expanded(
                              flex: s.min,
                              child: Container(
                                margin: const EdgeInsets.only(right: 2),
                                color: _segmentColor(s.type),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                      '도보 ${route.walkMin}분 · ${route.modes} · 환승 ${route.transfers}회',
                      style: const TextStyle(fontSize: 12.5)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
