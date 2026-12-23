import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/appointment_departure_calculator.dart';
import '../models.dart';
import '../schedule_view_model.dart';
import '../theme.dart';
import 'appointment_departure_settings_dialog.dart';
import '../widgets/state_views.dart';

class AppointmentTab extends StatelessWidget {
  final ValueChanged<Appointment> onOpenAppointment;
  final VoidCallback onAddAppointment;

  const AppointmentTab({
    super.key,
    required this.onOpenAppointment,
    required this.onAddAppointment,
  });

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ScheduleViewModel>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 10, Gap.screen, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: Tooltip(
              message: '약속 추가',
              child: FilledButton.icon(
                key: const Key('add-appointment-button'),
                onPressed: vm.isSaving ? null : onAddAppointment,
                icon: const Icon(Icons.add),
                label: const Text('약속 추가'),
              ),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Appointment>>(
            future: vm.appointmentsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LoadingView(message: '약속 목록을 불러오는 중…');
              }
              if (snapshot.hasError) {
                return ErrorView(
                  title: '약속 정보를 불러오지 못했어요',
                  onRetry: vm.retryAppointments,
                );
              }

              final upcoming = sortUpcomingAppointments(
                snapshot.data ?? const [],
                now: DateTime.now(),
              );
              return _appointmentList(context, vm, upcoming);
            },
          ),
        ),
      ],
    );
  }

  Widget _appointmentList(
    BuildContext context,
    ScheduleViewModel vm,
    List<Appointment> appointments,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, 16, Gap.screen, 24),
      children: [
        _savedHomeCard(context, vm),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text(
              '다가오는 약속',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 8),
            Text(
              '${appointments.length}',
              style: const TextStyle(color: AppColors.subText),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (appointments.isEmpty)
          Container(
            key: const Key('no-upcoming-appointments'),
            padding: const EdgeInsets.all(16),
            decoration: cardBox(),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '예정된 약속이 없어요',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  '약속을 추가하면 도착 시각 순으로 이곳에 표시됩니다.',
                  style: TextStyle(fontSize: 13, color: AppColors.subText),
                ),
              ],
            ),
          )
        else
          for (final appointment in appointments) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: cardBox(),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: Key('appointment-row-${appointment.id}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onOpenAppointment(appointment),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.primaryTint,
                      foregroundColor: AppColors.primary,
                      child: Icon(Icons.event_outlined),
                    ),
                    title: Text(
                      appointment.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${appointment.arrivalLabel} · ${appointment.place}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.subText,
                    ),
                  ),
                ),
              ),
            ),
          ],
      ],
    );
  }

  Widget _savedHomeCard(BuildContext context, ScheduleViewModel vm) {
    final home = vm.savedHome;
    return Container(
      key: const Key('saved-home-card'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: cardBox(),
      child: Row(
        children: [
          const Icon(Icons.home_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: vm.appointmentLocalSettingsLoading
                ? const Text('내 집 정보를 불러오는 중')
                : vm.appointmentLocalSettingsError != null
                    ? const Text('내 집 정보를 불러오지 못했어요')
                    : home == null
                        ? const Text(
                            '내 집을 등록하면 2호선 출발역을 추천해요.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                home.label,
                                key: const Key('saved-home-label'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${home.line2StationName ?? '2호선 역 미설정'} · '
                                '${home.walkingMinutes == null ? '걷기 시간 미설정' : '도보 ${home.walkingMinutes}분'}',
                                key: const Key('saved-home-station-and-walk'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.subText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
          ),
          if (vm.appointmentLocalSettingsError != null)
            TextButton(
              key: const Key('saved-home-retry'),
              onPressed: vm.appointmentLocalSettingsSaving
                  ? null
                  : vm.loadAppointmentLocalSettings,
              child: const Text('다시 시도'),
            )
          else
            TextButton.icon(
              key: Key(home == null
                  ? 'saved-home-register-button'
                  : 'saved-home-edit-button'),
              onPressed: vm.appointmentLocalSettingsLoading ||
                      vm.appointmentLocalSettingsSaving
                  ? null
                  : () => showDialog<void>(
                        context: context,
                        builder: (_) => const SavedHomeProfileDialog(),
                      ),
              icon: Icon(home == null ? Icons.add : Icons.edit_outlined),
              label: Text(home == null ? '내 집 등록' : '수정'),
            ),
        ],
      ),
    );
  }
}
