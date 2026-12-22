import 'package:world_holidays/world_holidays.dart';

// Korean holiday data is verified through 2027; 2028 is still provisional.
const _verifiedKoreanHolidayYears = {2024, 2025, 2026, 2027};

class Line2ServiceDayResolver {
  final WorldHolidays _holidays;

  Line2ServiceDayResolver({WorldHolidays? holidays})
      : _holidays = holidays ?? WorldHolidays();

  String? weekTagFor(DateTime date) {
    final year = date.year;
    if (!_verifiedKoreanHolidayYears.contains(year) ||
        !_holidays.getSupportedYears().contains(year) ||
        _holidays.isHoliday('KR', date)) {
      return null;
    }

    if (date.weekday == DateTime.saturday) return 'SAT';
    if (date.weekday == DateTime.sunday) return null;
    return 'DAY';
  }

  void dispose() => _holidays.dispose();
}
