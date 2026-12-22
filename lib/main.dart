import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'theme.dart';

void main() => runApp(const NeujiMapApp());

/// 늦지맵 v2 — UI만 구현 (로그인·결제·저장·POST/PUT/DELETE·상태관리 라이브러리 없음)
class NeujiMapApp extends StatelessWidget {
  const NeujiMapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '늦지맵',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeScreen(),
    );
  }
}
