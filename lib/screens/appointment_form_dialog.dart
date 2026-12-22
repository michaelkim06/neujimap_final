import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../schedule_view_model.dart';

class AppointmentFormDialog extends StatefulWidget {
  const AppointmentFormDialog({super.key});

  @override
  State<AppointmentFormDialog> createState() => _AppointmentFormDialogState();
}

class _AppointmentFormDialogState extends State<AppointmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _dateKey = GlobalKey<FormFieldState<DateTime>>();
  final _timeKey = GlobalKey<FormFieldState<TimeOfDay>>();
  final _titleController = TextEditingController();
  final _placeController = TextEditingController();
  bool _saving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    _placeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final date = _dateKey.currentState!.value!;
    final time = _timeKey.currentState!.value!;
    final viewModel = context.read<ScheduleViewModel>();
    final appointment = Appointment(
      id: '',
      title: _titleController.text.trim(),
      arriveDate: _formatDate(date),
      arriveAt: _formatTime(time),
      place: _placeController.text.trim(),
      leaveInMin: 0,
      leaveAt: '',
      etaAt: '',
      slackMin: 0,
      progress: 0,
      recommended: const RouteSummary(durationMin: 0, transfers: 0, walkMin: 0),
      prep: const [],
    );

    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    final created = await viewModel.createSchedule(appointment);
    if (!mounted) return;
    setState(() => _saving = false);
    if (created == null) {
      setState(() {
        _errorMessage = viewModel.mutationError ?? '일정을 저장하지 못했어요. 다시 시도해 주세요.';
      });
      return;
    }
    Navigator.pop(context, created);
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('약속 추가'),
        content: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('appointment-title'),
                  controller: _titleController,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: '약속 제목'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '약속 제목을 입력해 주세요.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('appointment-place'),
                  controller: _placeController,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: '약속 장소'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '약속 장소를 입력해 주세요.'
                      : null,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FormField<DateTime>(
                        key: _dateKey,
                        validator: (value) =>
                            value == null ? '약속 날짜를 선택해 주세요.' : null,
                        builder: (field) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            OutlinedButton(
                              key: const Key('appointment-date-picker'),
                              onPressed: _saving
                                  ? null
                                  : () async {
                                      final now = DateTime.now();
                                      final selected = await showDatePicker(
                                        context: context,
                                        initialDate: field.value ?? now,
                                        firstDate: DateTime(2000),
                                        lastDate: DateTime(2100, 12, 31),
                                      );
                                      if (selected != null && mounted) {
                                        field.didChange(
                                            DateUtils.dateOnly(selected));
                                      }
                                    },
                              child: Text(
                                field.value == null
                                    ? '날짜 선택'
                                    : localizations
                                        .formatMediumDate(field.value!),
                              ),
                            ),
                            if (field.errorText != null)
                              Text(
                                field.errorText!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FormField<TimeOfDay>(
                        key: _timeKey,
                        validator: (value) =>
                            value == null ? '도착 시각을 선택해 주세요.' : null,
                        builder: (field) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            OutlinedButton(
                              key: const Key('appointment-time-picker'),
                              onPressed: _saving
                                  ? null
                                  : () async {
                                      final selected = await showTimePicker(
                                        context: context,
                                        initialTime:
                                            field.value ?? TimeOfDay.now(),
                                      );
                                      if (selected != null && mounted) {
                                        field.didChange(selected);
                                      }
                                    },
                              child: Text(
                                field.value == null
                                    ? '시각 선택'
                                    : localizations.formatTimeOfDay(
                                        field.value!,
                                      ),
                              ),
                            ),
                            if (field.errorText != null)
                              Text(
                                field.errorText!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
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
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('저장'),
          ),
        ],
      ),
    );
  }
}
