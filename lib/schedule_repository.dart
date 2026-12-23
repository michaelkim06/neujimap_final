import 'api.dart';
import 'models.dart';

/// 화면/ViewModel 과 json-server(Api) 사이의 데이터 접근 계층
abstract interface class ScheduleRepository {
  Future<List<Appointment>> fetchAppointments({bool sample = false});
  Future<Appointment> createAppointment(Appointment appointment);
  Future<Appointment> patchAppointment(String id, Map<String, dynamic> fields);
  Future<void> deleteAppointment(String id);
  Future<List<RouteOption>> fetchRoutes(String appointmentId, RouteSort sort);
  Future<LastTrain?> fetchLastTrain();
}

class HttpScheduleRepository implements ScheduleRepository {
  const HttpScheduleRepository();

  @override
  Future<List<Appointment>> fetchAppointments({bool sample = false}) =>
      Api.appointments(sample: sample);

  @override
  Future<Appointment> createAppointment(Appointment appointment) =>
      Api.createAppointment(appointment);

  @override
  Future<Appointment> patchAppointment(
    String id,
    Map<String, dynamic> fields,
  ) =>
      Api.patchAppointment(id, fields);

  @override
  Future<void> deleteAppointment(String id) => Api.deleteAppointment(id);

  @override
  Future<List<RouteOption>> fetchRoutes(String appointmentId, RouteSort sort) =>
      Api.routes(appointmentId, sort);

  @override
  Future<LastTrain?> fetchLastTrain() => Api.lastTrain();
}
