import 'package:flutter_test/flutter_test.dart';
import 'package:mride/core/utils/time_formatter.dart';

void main() {
  final now = DateTime(2026, 10, 30, 14);

  test('formats minutes and hours before the 24-hour boundary', () {
    expect(
      formatAppTime(now.subtract(const Duration(minutes: 12)), now: now),
      '12m',
    );
    expect(
      formatAppTime(now.subtract(const Duration(hours: 5)), now: now),
      '5h',
    );
    expect(
      formatAppTime(now.subtract(const Duration(hours: 23)), now: now),
      '23h',
    );
  });

  test('uses local calendar labels after the elapsed period', () {
    expect(formatAppTime(DateTime(2026, 10, 29, 10), now: now), 'Yesterday');
    expect(formatAppTime(DateTime(2026, 10, 28).toUtc(), now: now), 'Oct 28');
    expect(formatAppTime(DateTime(2025, 10, 28), now: now), 'Oct 28, 2025');
    expect(formatAppTime(DateTime(2027, 10, 28), now: now), 'Oct 28, 2027');
  });

  test('recognizes yesterday across the calendar year boundary', () {
    expect(
      formatAppTime(DateTime(2025, 12, 31), now: DateTime(2026, 1, 1, 12)),
      'Yesterday',
    );
  });
}
