import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/appointment_local_settings.dart';
import '../schedule_view_model.dart';

class AppointmentDepartureSettingsDialog extends StatefulWidget {
  const AppointmentDepartureSettingsDialog({super.key});

  @override
  State<AppointmentDepartureSettingsDialog> createState() =>
      _AppointmentDepartureSettingsDialogState();
}

class _AppointmentDepartureSettingsDialogState
    extends State<AppointmentDepartureSettingsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _originLabelController;
  late final TextEditingController _travelMinutesController;
  late final TextEditingController _safetyBufferController;
  String? _errorMessage;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final settings =
        context.read<ScheduleViewModel>().appointmentDepartureSettings;
    _originLabelController =
        TextEditingController(text: settings.originLabel);
    _travelMinutesController = TextEditingController(
      text: settings.expectedTravelMinutes?.toString() ?? '',
    );
    _safetyBufferController =
        TextEditingController(text: settings.safetyBufferMinutes.toString());
  }

  @override
  void dispose() {
    _originLabelController.dispose();
    _travelMinutesController.dispose();
    _safetyBufferController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final viewModel = context.read<ScheduleViewModel>();
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await viewModel.saveAppointmentDepartureSettings(
        AppointmentDepartureSettings(
          originLabel: _originLabelController.text.trim(),
          expectedTravelMinutes: int.parse(_travelMinutesController.text),
          safetyBufferMinutes: int.parse(_safetyBufferController.text),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = '저장하지 못했어요: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _manageHome() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const SavedHomeProfileDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final savedHome = viewModel.savedHome;
    return AlertDialog(
      title: const Text('출발 정보 입력'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _originLabelController,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: '출발지 표시명 (선택)',
                  hintText: '예: 집, 학교, 회사',
                ),
              ),
              if (savedHome != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _saving
                        ? null
                        : () {
                            _originLabelController.text = savedHome.label;
                          },
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('내 집 사용'),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextFormField(
                controller: _travelMinutesController,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '예상 이동 시간 (분)',
                  hintText: '예: 30',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '예상 이동 시간을 입력해 주세요.';
                  }
                  final minutes = int.tryParse(value);
                  if (minutes == null || minutes < 0) {
                    return '0 이상의 분 단위 숫자를 입력해 주세요.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _safetyBufferController,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '안전 여유 시간 (분)',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '안전 여유 시간을 입력해 주세요.';
                  }
                  final minutes = int.tryParse(value);
                  if (minutes == null || minutes < 0) {
                    return '0 이상의 분 단위 숫자를 입력해 주세요.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                '내 집 정보는 이 기기에만 저장됩니다. 주소로 이동 시간을 계산하지 않으므로 예상 이동 시간은 직접 입력해 주세요.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saving ? null : _manageHome,
                  icon: const Icon(Icons.home_work_outlined),
                  label: Text(savedHome == null ? '내 집 등록' : '내 집 수정'),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('저장'),
        ),
      ],
    );
  }
}

class SavedHomeProfileDialog extends StatefulWidget {
  const SavedHomeProfileDialog({super.key});

  @override
  State<SavedHomeProfileDialog> createState() => _SavedHomeProfileDialogState();
}

class _SavedHomeProfileDialogState extends State<SavedHomeProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _homeController;
  String? _errorMessage;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _homeController = TextEditingController(
      text: context.read<ScheduleViewModel>().savedHome?.label ?? '',
    );
  }

  @override
  void dispose() {
    _homeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await context
          .read<ScheduleViewModel>()
          .saveHomeProfile(SavedHomeProfile(_homeController.text.trim()));
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = '내 집 정보를 저장하지 못했어요: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('내 집 정보 삭제'),
        content: const Text('저장된 내 집 정보를 이 기기에서 삭제할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await context.read<ScheduleViewModel>().deleteSavedHome();
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = '내 집 정보를 삭제하지 못했어요: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSavedHome = context.watch<ScheduleViewModel>().savedHome != null;
    return AlertDialog(
      title: Text(hasSavedHome ? '내 집 수정' : '내 집 등록'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _homeController,
              enabled: !_saving,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '집 이름 또는 주소',
                hintText: '예: 아파트 이름 또는 도로명 주소',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? '집 이름이나 주소를 입력해 주세요.'
                  : null,
            ),
            const SizedBox(height: 8),
            Text(
              '주소는 json-server로 전송하지 않고 이 기기에만 저장합니다.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (hasSavedHome)
          TextButton(
            onPressed: _saving ? null : _delete,
            child: const Text('삭제'),
          ),
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('저장'),
        ),
      ],
    );
  }
}
