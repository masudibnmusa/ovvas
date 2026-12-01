import 'dart:math' as math;

import 'dates.dart';

/// When to notify before a subscription runs out. Names are stored in the database.
enum SubscriptionReminder { sevenDays, threeDays, oneDay, oneHour, atExpiry }

/// Something the user paid for that runs out, e.g. "ChatGPT Plus".
class Subscription {
  const Subscription({
    required this.id,
    required this.name,
    required this.purchaseDate,
    this.years = 0,
    this.months = 0,
    this.days = 0,
    this.reminders = const {},
  });

  final String id;
  final String name;

  /// Calendar day, no time part.
  final DateTime purchaseDate;
  final int years;
  final int months;
  final int days;
  final Set<SubscriptionReminder> reminders;

  /// Last valid day. A month that is too short uses its last day (Jan 31 plus
  /// one month is Feb 28 or 29). Days are added after years and months.
  DateTime get expiryDate {
    final month = DateTime(purchaseDate.year + years, purchaseDate.month + months);
    return DateTime(month.year, month.month, math.min(purchaseDate.day, daysInMonth(month)) + days);
  }

  /// The purchase has no time of day, so it stays valid until [expiryDate]
  /// is over, in the phone's current time zone.
  DateTime get expiresAt => addDays(expiryDate, 1);

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  /// Whole calendar days left. 0 on the last day, when [hoursLeft] applies.
  int daysLeft(DateTime now) => daysBetween(now, expiryDate);

  int hoursLeft(DateTime now) => expiresAt.difference(now).inHours;

  DateTime reminderTime(SubscriptionReminder r) => switch (r) {
    SubscriptionReminder.sevenDays => addDays(expiresAt, -7),
    SubscriptionReminder.threeDays => addDays(expiresAt, -3),
    SubscriptionReminder.oneDay => addDays(expiresAt, -1),
    SubscriptionReminder.oneHour => expiresAt.subtract(const Duration(hours: 1)),
    SubscriptionReminder.atExpiry => expiresAt,
  };
}
