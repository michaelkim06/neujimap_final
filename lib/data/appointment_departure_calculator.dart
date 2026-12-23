import '../models.dart';

List<Appointment> sortUpcomingAppointments(
  Iterable<Appointment> appointments, {
  required DateTime now,
}) {
  final upcoming = appointments.where((appointment) {
    final arrivalAt = appointmentArrivalDateTime(appointment);
    return arrivalAt != null && arrivalAt.isAfter(now);
  }).toList();

  upcoming.sort((left, right) {
    final arrivalComparison = appointmentArrivalDateTime(left)!
        .compareTo(appointmentArrivalDateTime(right)!);
    return arrivalComparison != 0
        ? arrivalComparison
        : left.id.compareTo(right.id);
  });
  return upcoming;
}

DateTime? appointmentArrivalDateTime(Appointment appointment) {
  final date = appointment.arriveDate?.trim();
  final time = appointment.arriveAt.trim();
  if (date == null || date.isEmpty) return null;

  final dateMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(date);
  final timeMatch = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(time);
  if (dateMatch == null || timeMatch == null) return null;

  final year = int.parse(dateMatch.group(1)!);
  final month = int.parse(dateMatch.group(2)!);
  final day = int.parse(dateMatch.group(3)!);
  final hour = int.parse(timeMatch.group(1)!);
  final minute = int.parse(timeMatch.group(2)!);
  if (hour > 23 || minute > 59) return null;

  final arrival = DateTime(year, month, day, hour, minute);
  if (arrival.year != year ||
      arrival.month != month ||
      arrival.day != day) {
    return null;
  }
  return arrival;
}

DateTime? calculateRecommendedDepartureTime({
  required DateTime? appointmentArrivalAt,
  required int? expectedTravelMinutes,
  required int? safetyBufferMinutes,
}) {
  if (appointmentArrivalAt == null ||
      expectedTravelMinutes == null ||
      safetyBufferMinutes == null ||
      expectedTravelMinutes < 0 ||
      safetyBufferMinutes < 0) {
    return null;
  }

  return appointmentArrivalAt.subtract(
    Duration(minutes: expectedTravelMinutes + safetyBufferMinutes),
  );
}
