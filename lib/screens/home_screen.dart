import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import 'appointment_tab.dart';
import 'dark_pattern_comparison_screen.dart';
import 'last_train_tab.dart';
import 'origin_sheet.dart';
import 'route_list.dart';

enum Mode { appointment, lastTrain, darkPattern }

/// 홈 — 폭 < 600: S1/S3/S7 (모드 전환 + TabBarView) · 폭 ≥ 600: S6 2단 배치
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 3, vsync: this);
  bool _honestVersionSelected = false;
  bool _honestPromptDismissed = false;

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

  Future<void> _editOrigin(ScheduleViewModel vm) async {
    final r = await showOriginSheet(context, vm.originLabel);
    if (r != null) {
      vm.setOrigin(r);
    }
  }

  Future<void> _openRoutes(Appointment a) async {
    await Navigator.push<RouteOption>(
      context,
      MaterialPageRoute(
        builder: (_) => RouteListScreen(appointment: a),
      ),
    );
  }

  Future<void> _createPresetSchedule(ScheduleViewModel vm) async {
    final created = await vm.createSchedule(
      const Appointment(
        id: '',
        title: '새 저녁 약속',
        arriveAt: '20:00',
        place: '홍대입구역 2번 출구',
        leaveInMin: 35,
        leaveAt: '19:15',
        etaAt: '19:55',
        slackMin: 5,
        progress: 0.45,
        recommended: RouteSummary(durationMin: 40, transfers: 0, walkMin: 8),
        prep: [
          PrepStep(time: '18:55', label: '준비 시작'),
          PrepStep(time: '19:15', label: '출발', isDeparture: true),
        ],
      ),
    );
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          created != null
              ? '‘${created.title}’ 일정을 저장했어요'
              : (vm.mutationError ?? '일정을 저장하지 못했어요'),
        ),
      ),
    );
  }

  AppointmentTab _appointmentTab(
    ScheduleViewModel vm, {
    required bool wide,
  }) =>
      AppointmentTab(
        onEditOrigin: () => _editOrigin(vm),
        onOpenRoutes: wide ? null : _openRoutes,
      );

  DarkPatternComparisonScreen _darkPatternScreen() =>
      DarkPatternComparisonScreen(
        honestVersionSelected: _honestVersionSelected,
        honestPromptDismissed: _honestPromptDismissed,
        onVersionChanged: (value) =>
            setState(() => _honestVersionSelected = value),
        onDismissHonestPrompt: () =>
            setState(() => _honestPromptDismissed = true),
      );

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScheduleViewModel>();
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          // 적응형 레이아웃 — 중단점 600
          builder: (context, box) =>
              box.maxWidth >= 600 ? _wideLayout(vm) : _phoneLayout(vm),
        ),
      ),
    );
  }

  // ───────── 폰 (S1 · S3 · S7) ─────────
  Widget _phoneLayout(ScheduleViewModel vm) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 16, Gap.screen, 0),
          child: Row(
            children: [
              Text('늦지맵', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              if (_mode == Mode.appointment)
                IconButton(
                  tooltip: '약속 추가',
                  icon: const Icon(Icons.add),
                  onPressed: vm.isSaving ? null : () => _createPresetSchedule(vm),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 12, Gap.screen, 0),
          child: _modeToggle(),
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: [
              _appointmentTab(vm, wide: false),
              const LastTrainTab(),
              _darkPatternScreen(),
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
        ButtonSegment(value: Mode.darkPattern, label: Text('다크패턴 비교')),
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
  Widget _wideLayout(ScheduleViewModel vm) {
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
            NavigationRailDestination(
                icon: Icon(Icons.compare_arrows), label: Text('다크패턴 비교')),
          ],
        ),
        const VerticalDivider(width: 1),
        if (_mode == Mode.appointment) ...[
          // ② 홈 패널 (S1 위젯 재사용) · ③ 경로 선택 패널 (S2 위젯 재사용) — P07 P06 화면 이동 없이 비교
          SizedBox(width: 420, child: _appointmentTab(vm, wide: true)),
          const VerticalDivider(width: 1),
          Expanded(child: _routePane(vm)),
        ] else if (_mode == Mode.lastTrain)
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: const LastTrainTab(),
              ),
            ),
          )
        else
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _darkPatternScreen(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _routePane(ScheduleViewModel vm) {
    return FutureBuilder<List<Appointment>>(
      future: vm.appointmentsFuture,
      builder: (context, snap) {
        final list = snap.data;
        if (list == null || list.isEmpty) return const SizedBox.shrink();
        final current = list.first;
        return RouteListPane(
          appointmentId: current.id,
          selectedId: vm.chosenRoute?.id,
          onConfirmed: (r) async {
            final messenger = ScaffoldMessenger.of(context);
            final ok = await vm.selectRoute(current, r);
            if (!context.mounted) return;
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  ok
                      ? '${r.departAt} 출발 경로로 바꿨어요'
                      : (vm.mutationError ?? '경로 변경을 저장하지 못했어요'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
