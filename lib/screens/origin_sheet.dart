import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/state_views.dart';

/// S4 출발지 설정 — S1 출발지 칩에서 showModalBottomSheet 로 연다
Future<OriginResult?> showOriginSheet(BuildContext context, String currentLabel) {
  return showModalBottomSheet<OriginResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true, // 아래로 밀어 닫기 (P03)
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => OriginSheet(initialLabel: currentLabel),
  );
}

class OriginSheet extends StatefulWidget {
  final String initialLabel;
  const OriginSheet({super.key, required this.initialLabel});

  @override
  State<OriginSheet> createState() => _OriginSheetState();
}

class _OriginSheetState extends State<OriginSheet> {
  static const _quickOrigins = ['집', '학교', '현재 위치'];

  late String _label =
      widget.initialLabel == '현재 위치' ? '집' : widget.initialLabel;
  final _controller = TextEditingController();
  // STATE: 검색어 · 고른 주소 → 주소 검색창(②) · 검색 결과 목록(③) · 출발지 확정(⑤) (시트 안 setState)
  String _query = '';
  Address? _picked;
  late Future<List<Address>> _future = Api.addresses(); // GET /addresses

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _asLabel => _label == '집' ? '‘집’으로' : '‘$_label’로';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('출발지 설정',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(
                    tooltip: '닫기',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _quickChips(),
              const SizedBox(height: 14),
              _searchField(),
              const SizedBox(height: 8),
              Expanded(
                child: FutureBuilder<List<Address>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const LoadingView(message: '주소 목록 불러오는 중…');
                    }
                    if (snap.hasError) {
                      return ErrorView(
                        title: '주소를 불러오지 못했어요',
                        onRetry: () =>
                            setState(() => _future = Api.addresses()),
                      );
                    }
                    return _results(snap.data ?? []);
                  },
                ),
              ),
              _confirmButton(),
            ],
          ),
        ),
      ),
    );
  }

  // ① 빠른 출발지 — Row of ChoiceChip
  Widget _quickChips() {
    // P06 다시 타이핑하지 않음 · P07 숙련자 지름길
    return Wrap(
      spacing: 8,
      children: [
        for (final q in _quickOrigins)
          ChoiceChip(
            label: Text(q),
            selected: _label == q,
            showCheckmark: false,
            selectedColor: AppColors.primary,
            labelStyle: TextStyle(
              color: _label == q ? Colors.white : AppColors.text,
              fontWeight: _label == q ? FontWeight.w700 : FontWeight.w400,
            ),
            onSelected: (_) {
              if (q == '현재 위치') {
                // 위치 권한·GPS 는 쓰지 않음 — 라벨만 바꿔 돌려준다 (가짜 결과)
                Navigator.pop(context, const OriginResult('현재 위치', null));
              } else {
                setState(() => _label = q);
              }
            },
          ),
      ],
    );
  }

  // ② 주소 검색창 — TextField + InputDecoration(label · helper · suffix clear)
  Widget _searchField() {
    // P05 입력 예시를 항상 보여줘 검색 실패 예방 · P10 형식 안내
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.search,
      onChanged: (v) => setState(() {
        _query = v.trim();
        _picked = null;
      }),
      decoration: InputDecoration(
        labelText: '$_label 주소 검색',
        helperText: '예) 도로명 + 건물번호 · 건물명 · 지번',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: '지우기',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _controller.clear();
                  setState(() {
                    _query = '';
                    _picked = null;
                  });
                },
              ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _results(List<Address> all) {
    if (_query.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 12),
          const Text('도로명 + 건물번호로 검색해 보세요',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.subText)),
          const SizedBox(height: 16),
          _mapFallbackButton(primary: false),
        ],
      );
    }
    // 검색어가 포함된 주소만 화면에 표시 (서버 데이터는 그대로)
    final hits = all
        .where((a) =>
            a.road.contains(_query) ||
            a.jibun.contains(_query) ||
            a.building.contains(_query))
        .toList();

    if (hits.isEmpty) {
      // S5 ④ 검색 결과 없음 — 입력값을 보여주고 고칠 방법 + 대체 경로를 1순위로
      // P09 오류 인식·복구 · P05
      return ListView(
        children: [
          const SizedBox(height: 16),
          Text('‘$_query’ 검색 결과가 없어요',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('도로명 + 건물번호로 다시 입력해 보세요\n예) 송도과학로 85',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.subText)),
          const SizedBox(height: 16),
          _mapFallbackButton(primary: true),
        ],
      );
    }

    // ③ 검색 결과 목록 — ListView + ListTile (일치 글자 굵게)
    // P06 입력한 글자가 어디에 맞았는지 바로 인식 · P02
    return ListView(
      children: [
        for (final a in hits)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            selected: _picked?.id == a.id,
            selectedTileColor: AppColors.primaryTint,
            title: _highlight(a.road),
            subtitle: Text(
              [a.jibun, if (a.building.isNotEmpty) a.building].join(' · '),
              style: const TextStyle(fontSize: 12, color: AppColors.subText),
            ),
            trailing: _picked?.id == a.id
                ? const Icon(Icons.check_circle, color: AppColors.primary)
                : null,
            onTap: () => setState(() => _picked = a),
          ),
        const SizedBox(height: 8),
        _mapFallbackButton(primary: false),
      ],
    );
  }

  Widget _highlight(String text) {
    final i = text.indexOf(_query);
    if (i < 0) return Text(text);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, i)),
        TextSpan(
          text: _query,
          style: const TextStyle(
              color: AppColors.primary, fontWeight: FontWeight.w700),
        ),
        TextSpan(text: text.substring(i + _query.length)),
      ]),
      style: const TextStyle(fontSize: 14.5, color: AppColors.text),
    );
  }

  // ④ 대체 경로 — OutlinedButton (결과 0건이면 FilledButton 으로 승격)
  Widget _mapFallbackButton({required bool primary}) {
    // P09 P03 검색이 안 돼도 막히지 않음
    const label = '찾는 주소가 없나요? 지도에서 직접 고르기';
    if (primary) {
      return FilledButton(
        onPressed: _mapNotice,
        child: const Text('지도에서 직접 고르기'),
      );
    }
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: _mapNotice,
      child: const Text(label),
    );
  }

  // 지도 화면은 디자인 가이드(S1–S6)에 없으므로 만들지 않고 안내만 한다
  void _mapNotice() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('지도에서 고르기'),
        content: const Text('이 기능은 이번 데모에서 열리지 않아요.\n검색창에 도로명 + 건물번호로 입력해 주세요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  // ⑤ 출발지 확정 — FilledButton → Navigator.pop(result)
  Widget _confirmButton() {
    // P01 P05 무엇이 바뀌는지 누르기 전에 앎 · 저장하지 않음 (POST·PUT 금지)
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        child: FilledButton(
          onPressed: _picked == null
              ? null
              : () => Navigator.pop(context, OriginResult(_label, _picked)),
          child: Text(_picked == null
              ? '검색 결과에서 주소를 고르세요'
              : '이 주소를 $_asLabel 사용'),
        ),
      ),
    );
  }
}
