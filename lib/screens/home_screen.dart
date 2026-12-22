import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import 'appointment_tab.dart';
import 'last_train_tab.dart';
import 'origin_sheet.dart';
import 'route_list.dart';

enum Mode { appointment, lastTrain }

/// 홈 — 폭 < 600: S1/S3 (모드 전환 + TabBarView) · 폭 ≥ 600: S6 2단 배치
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  // STATE: 현재 모드 → 모드 전환(A-1) · 출발 카운트다운(A-3) 배경색 (S1·S3 공유) — 표시만, 전역 상태관리 구현 안 함
  late final TabController _tab = TabController(length: 2, vsync: this);

  // STATE: 출발지 → 출발지 칩(A-2) · 출발 카운트다운(A-3) 출발 시각 (출발지 설정 S4에서 변경)
  String _originLabel = '집';
  Address? _originAddress;

  // STATE: 확정 경로 → 추천 경로 요약(A-5) · 출발 카운트다운(A-3) (경로 선택 S2에서 변경)
  RouteOption? _chosenRoute;

  bool _sample = false;
  late Future<List<Appointment>> _appointments = Api.appointments();

  @override
  void initState() {
    super.initState();
    _tab.addListener(() => setState(() {})); // 스와이프해도 모드 전환 버튼이 따라오게
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Mode get _mode => Mode.values[_tab.index];

  void _retry() =>
      setState(() => _appointments = Api.appointments(sample: _sample));

  void _loadSample() => setState(() {
        _sample = true;
        _chosenRoute = null;
        _appointments = Api.appointments(sample: true);
      });

  Future<void> _editOrigin() async {
    final r = await showOriginSheet(context, _originLabel);
    if (r != null) {
      setState(() {
        _originLabel = r.label;
        _originAddress = r.address;
      });
    }
  }

  Future<void> _openRoutes(Appointment a) async {
    final r = await Navigator.push<RouteOption>(
      context,
      MaterialPageRoute(
        builder: (_) => RouteListScreen(
          appointment: a,
          originLabel: _originLabel,
          selectedId: _chosenRoute?.id,
        ),
      ),
    );
    if (r != null) setState(() => _chosenRoute = r);
  }

  AppointmentTab _appointmentTab({required bool wide}) => AppointmentTab(
        future: _appointments,
        onRetry: _retry,
        onSample: _loadSample,
        originLabel: _originLabel,
        originAddress: _originAddress,
        chosenRoute: _chosenRoute,
        onEditOrigin: _editOrigin,
        onOpenRoutes: wide ? null : _openRoutes,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          // 적응형 레이아웃 — 중단점 600
          builder: (context, box) =>
              box.maxWidth >= 600 ? _wideLayout() : _phoneLayout(),
        ),
      ),
    );
  }

  // ───────── 폰 (S1 · S3) ─────────
  Widget _phoneLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 16, Gap.screen, 0),
          child: Text('늦지맵', style: Theme.of(context).textTheme.titleLarge),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 0),
          child: _modeToggle(),
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              _appointmentTab(wide: false),
              const LastTrainTab(),
            ],
          ),
        ),
      ],
    );
  }

  // A-1 모드 전환 — SegmentedButton<Mode> (TabController 와 연결, 좌우 스와이프도 가능)
  Widget _modeToggle() {
    // P01 지금 어떤 모드인지 항상 보임 · P04 표준 세그먼트 패턴, 모드마다 다른 색
    final selectedColor =
        _mode == Mode.appointment ? AppColors.primary : AppColors.night;
    return SegmentedButton<Mode>(
      segments: const [
        ButtonSegment(value: Mode.appointment, label: Text('약속 모드')),
        ButtonSegment(value: Mode.lastTrain, label: Text('막차 모드')),
      ],
      selected: {_mode},
      showSelectedIcon: false,
      onSelectionChanged: (s) => _tab.animateTo(s.first.index),
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.segment, width: 4)),
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? selectedColor
                : AppColors.segment),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.subText),
      ),
    );
  }

  // ───────── 넓은 화면 (S6) ─────────
  Widget _wideLayout() {
    return Row(
      children: [
        // ① 모드 내비 — 폰의 SegmentedButton → 넓은 화면에서는 NavigationRail (P04)
        NavigationRail(
          selectedIndex: _tab.index,
          onDestinationSelected: (i) => setState(() => _tab.index = i),
          labelType: NavigationRailLabelType.all,
          indicatorColor: AppColors.primaryTint,
          leading: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 12),
            child: Text('늦지맵',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge!
                    .copyWith(fontSize: 16)),
          ),
          destinations: const [
            NavigationRailDestination(
                icon: Icon(Icons.schedule), label: Text('약속')),
            NavigationRailDestination(
                icon: Icon(Icons.nightlight_outlined), label: Text('막차')),
          ],
        ),
        const VerticalDivider(width: 1),
        if (_mode == Mode.appointment) ...[
          // ② 홈 패널 (S1 위젯 재사용) · ③ 경로 선택 패널 (S2 위젯 재사용) — P07 P06 화면 이동 없이 비교
          SizedBox(width: 420, child: _appointmentTab(wide: true)),
          const VerticalDivider(width: 1),
          Expanded(child: _routePane()),
        ] else
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: const LastTrainTab(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _routePane() {
    return FutureBuilder<List<Appointment>>(
      future: _appointments,
      builder: (context, snap) {
        final list = snap.data;
        if (list == null || list.isEmpty) return const SizedBox.shrink();
        return RouteListPane(
          appointmentId: list.first.id,
          selectedId: _chosenRoute?.id,
          onConfirmed: (r) {
            setState(() => _chosenRoute = r);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${r.departAt} 출발 경로로 바꿨어요 (데모)')),
            );
          },
        );
      },
    );
  }
}
