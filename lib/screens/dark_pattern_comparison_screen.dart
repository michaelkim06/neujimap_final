import 'package:flutter/material.dart';

import '../theme.dart';

class DarkPatternComparisonScreen extends StatelessWidget {
  final bool compact;
  final bool honestVersionSelected;
  final bool honestPromptDismissed;
  final ValueChanged<bool> onVersionChanged;
  final VoidCallback onDismissHonestPrompt;

  const DarkPatternComparisonScreen({
    super.key,
    this.compact = false,
    required this.honestVersionSelected,
    required this.honestPromptDismissed,
    required this.onVersionChanged,
    required this.onDismissHonestPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final showPrompt = !honestVersionSelected || !honestPromptDismissed;
    if (compact) return _buildCompact(context, showPrompt);

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 16, Gap.screen, 24),
      children: [
        Text('다크패턴 비교', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '교육용 시뮬레이션',
              style: TextStyle(
                color: AppColors.night,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          '반복 간섭(나깅)은 거절 의사를 밝혔는데도 같은 요청을 반복해 사용자를 압박하는 방식입니다. 정직한 버전은 거절을 존중합니다.',
          style: TextStyle(color: AppColors.subText),
        ),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('다크패턴 예시 (×)'),
            ),
            ButtonSegment(
              value: true,
              label: Text('정직한 버전 (○)'),
            ),
          ],
          selected: {honestVersionSelected},
          showSelectedIcon: false,
          onSelectionChanged: (selected) => onVersionChanged(selected.first),
        ),
        const SizedBox(height: 16),
        if (showPrompt)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: cardBox(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  honestVersionSelected ? '정직한 버전 (○)' : '다크패턴 예시 (×)',
                  style: const TextStyle(
                    color: AppColors.subText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '막차 알람을 설정하시겠어요?',
                  key: Key('dark-pattern-request'),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const Key('simulated-alarm-button'),
                        onPressed: () => _showSimulationNotice(context),
                        child: const Text('알람 설정'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('simulated-refusal-button'),
                        onPressed: honestVersionSelected
                            ? onDismissHonestPrompt
                            : () {},
                        child: const Text('괜찮아요'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: cardBox(),
            child: const Text('요청을 닫았어요. 이 데모 세션에서는 다시 표시하지 않습니다.'),
          ),
      ],
    );
  }

  Widget _buildCompact(BuildContext context, bool showPrompt) => Container(
        key: const Key('dark-pattern-comparison-section'),
        decoration: cardBox(),
        child: Material(
          color: Colors.transparent,
          child: ExpansionTile(
            title: const Text(
              '교육용 다크패턴 비교',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              '거절에 대한 반응을 비교해요. 실제 알람은 설정되지 않습니다.',
              style: TextStyle(fontSize: 12),
            ),
            tilePadding: const EdgeInsets.symmetric(horizontal: 14),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('다크패턴 예시 (×)')),
                  ButtonSegment(value: true, label: Text('정직한 버전 (○)')),
                ],
                selected: {honestVersionSelected},
                showSelectedIcon: false,
                onSelectionChanged: (selected) =>
                    onVersionChanged(selected.first),
              ),
              const SizedBox(height: 10),
              if (showPrompt)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '막차 알람을 설정하시겠어요?',
                        key: Key('dark-pattern-request'),
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              key: const Key('simulated-alarm-button'),
                              onPressed: () => _showSimulationNotice(context),
                              child: const Text('알람 설정'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('simulated-refusal-button'),
                              onPressed: honestVersionSelected
                                  ? onDismissHonestPrompt
                                  : () {},
                              child: const Text('괜찮아요'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                const Text(
                  '요청을 닫았어요. 이 데모 세션에서는 다시 표시하지 않습니다.',
                ),
            ],
          ),
        ),
      );

  void _showSimulationNotice(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('교육용 시뮬레이션입니다. 실제 알람은 설정되지 않았어요.'),
        ),
      );
  }
}
