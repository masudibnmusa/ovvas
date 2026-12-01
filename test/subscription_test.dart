import 'package:flutter_test/flutter_test.dart';
import 'package:ovvas/domain/subscription.dart';

Subscription _sub(DateTime bought, {int years = 0, int months = 0, int days = 0}) =>
    Subscription(id: 's', name: 'ChatGPT Plus', purchaseDate: bought, years: years, months: months, days: days);

void main() {
  test('expiry date adds years, months and days', () {
    expect(_sub(DateTime(2026, 11, 26), months: 1).expiryDate, DateTime(2026, 12, 26));
    expect(_sub(DateTime(2026, 11, 26), days: 30).expiryDate, DateTime(2026, 12, 26));
    expect(_sub(DateTime(2026, 11, 26), years: 1, months: 2, days: 15).expiryDate, DateTime(2028, 2, 10));
  });

  test('expiry date handles month lengths and leap years', () {
    expect(_sub(DateTime(2026, 1, 31), months: 1).expiryDate, DateTime(2026, 2, 28));
    expect(_sub(DateTime(2028, 1, 31), months: 1).expiryDate, DateTime(2028, 2, 29));
    expect(_sub(DateTime(2028, 2, 29), years: 1).expiryDate, DateTime(2029, 2, 28));
    expect(_sub(DateTime(2028, 2, 29), years: 4).expiryDate, DateTime(2032, 2, 29));
    expect(_sub(DateTime(2026, 8, 31), months: 6).expiryDate, DateTime(2027, 2, 28));
    expect(_sub(DateTime(2028, 2, 28), days: 2).expiryDate, DateTime(2028, 3, 1));
  });

  test('valid through the end of the expiry date', () {
    final s = _sub(DateTime(2026, 11, 26), months: 1);
    expect(s.isExpiredAt(DateTime(2026, 12, 26, 23, 59, 59)), isFalse);
    expect(s.isExpiredAt(DateTime(2026, 12, 27)), isTrue);
    expect(s.daysLeft(DateTime(2026, 12, 14, 18)), 12);
    expect(s.daysLeft(DateTime(2026, 12, 25, 23, 59)), 1);
    expect(s.daysLeft(DateTime(2026, 12, 26)), 0);
    expect(s.hoursLeft(DateTime(2026, 12, 26, 18, 30)), 5);
    expect(s.hoursLeft(DateTime(2026, 12, 26, 23, 30)), 0);
  });

  test('reminders count back from the moment it expires', () {
    final s = _sub(DateTime(2026, 11, 26), months: 1);
    expect(
      [for (final r in SubscriptionReminder.values) s.reminderTime(r)],
      [
        DateTime(2026, 12, 20),
        DateTime(2026, 12, 24),
        DateTime(2026, 12, 26),
        DateTime(2026, 12, 26, 23),
        DateTime(2026, 12, 27),
      ],
    );
  });
}
