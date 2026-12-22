import 'package:flutter/material.dart';

/// 디자인 가이드 — "숫자 하나, 색 두 개, 모드는 색으로 구분"
const neujimapBrandHeroTag = 'neujimap-brand-mark';

class AppColors {
  static const primary = Color(0xFF2346D9); // 약속 모드 · 주요 버튼
  static const night = Color(0xFF0F1A3D); // 막차 모드 배경
  static const urgent = Color(0xFFC2410C); // 출발·마감 시각에만 사용
  static const urgentTint = Color(0xFFFFF1E8);
  static const urgentBorder = Color(0xFFF5C6A5);
  static const text = Color(0xFF15181F);
  static const subText = Color(0xFF5B6270);
  static const faint = Color(0xFF8A909C);
  static const surface = Color(0xFFF4F6FA);
  static const segment = Color(0xFFEEF1F7);
  static const line = Color(0xFFE1E5EC);
  static const walk = Color(0xFFB8BFCC);
  static const primaryTint = Color(0xFFE8ECFB);
}

/// 간격 4·8·12·16·20 · 화면 좌우 여백 20
class Gap {
  static const screen = 20.0;
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    textTheme: const TextTheme(
      // 출발 카운트다운 숫자 (56–64 / Black)
      displayLarge: TextStyle(
        fontSize: 64,
        fontWeight: FontWeight.w900,
        height: 1,
        letterSpacing: -2,
      ),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
      titleMedium: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 15),
      bodyMedium: TextStyle(fontSize: 14),
      bodySmall: TextStyle(fontSize: 12.5, color: AppColors.subText),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

/// 카드 공통 테두리 (모서리 16)
BoxDecoration cardBox({Color border = AppColors.line, double width = 1}) =>
    BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: border, width: width),
    );
