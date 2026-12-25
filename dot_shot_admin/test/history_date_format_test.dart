import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_admin/core/utils/date_formatter.dart';

void main() {
  group('Admin DateFormatter Tests', () {
    test('formats standard YYYY-MM-DD date to D MMM YYYY', () {
      expect(DateFormatter.formatDateString('2026-10-17'), '17 Oct 2026');
      expect(DateFormatter.formatDateString('2026-10-01'), '1 Oct 2026');
      expect(DateFormatter.formatDateString('2026-01-05'), '5 Jan 2026');
    });

    test('formatFullDate formats DateTime to D MMM YYYY without zero padding', () {
      expect(DateFormatter.formatFullDate(DateTime(2026, 10, 1)), '1 Oct 2026');
      expect(DateFormatter.formatFullDate(DateTime(2026, 10, 17)), '17 Oct 2026');
    });
  });
}
