import 'package:flutter_test/flutter_test.dart';
import 'package:neujimap_v2/data/line2_service_day_resolver.dart';

void main() {
  late Line2ServiceDayResolver resolver;

  setUp(() {
    resolver = Line2ServiceDayResolver();
  });

  tearDown(() {
    resolver.dispose();
  });

  test('maps verified non-holiday weekdays and Saturdays', () {
    expect(resolver.weekTagFor(DateTime(2026, 12, 23)), 'DAY');
    expect(resolver.weekTagFor(DateTime(2026, 12, 26)), 'SAT');
  });

  test('does not assign a schedule to Sundays or public holidays', () {
    expect(resolver.weekTagFor(DateTime(2026, 12, 27)), isNull);
    expect(resolver.weekTagFor(DateTime(2026, 12, 25)), isNull);
  });

  test('does not classify a year with unverified Korean holiday data', () {
    expect(resolver.weekTagFor(DateTime(2028, 4, 4)), isNull);
  });
}
