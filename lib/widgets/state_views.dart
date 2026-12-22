import 'package:flutter/material.dart';

import '../theme.dart';

/// S5 ① 로딩 — 무엇을 기다리는지 문구로 표시
class LoadingView extends StatelessWidget {
  final String message;
  const LoadingView({super.key, this.message = '불러오는 중…'});

  @override
  Widget build(BuildContext context) {
    // P01 시스템 상태 표시
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(color: AppColors.subText)),
        ],
      ),
    );
  }
}

/// S5 ② 오류 — 무엇이 안 됐는지 + 어떻게 하면 되는지 + 다시 시도
class ErrorView extends StatelessWidget {
  final String title;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.title, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    // P09 오류를 사람 말로 + 복구 경로 · P02 기술 용어(500, timeout) 노출 X
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.urgent),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text(
              '서버에 연결할 수 없어요.\n인터넷 연결을 확인한 뒤 다시 시도해 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.subText),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
              onPressed: onRetry,
              child: const Text('다시 시도'),
            ),
          ],
        ),
      ),
    );
  }
}

/// S5 ③④ 빈 상태 — 빈 화면 대신 다음 행동을 안내
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    // P10 첫 사용 안내 · P08 간결한 화면
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.subText),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.subText)),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: onAction,
                child: Text(actionLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
