import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'schedule_view_model.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

void main() => runApp(const NeujiMapApp());

/// 늦지맵 v2 — Provider(ScheduleViewModel) + json-server GET/POST/PATCH
class NeujiMapApp extends StatelessWidget {
  final ScheduleViewModel? viewModel;

  const NeujiMapApp({super.key, this.viewModel});

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: '늦지맵',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeScreen(),
    );
    if (viewModel != null) {
      return ChangeNotifierProvider<ScheduleViewModel>.value(
        value: viewModel!,
        child: app,
      );
    }
    return ChangeNotifierProvider<ScheduleViewModel>(
      create: (_) => ScheduleViewModel(),
      child: app,
    );
  }
}
