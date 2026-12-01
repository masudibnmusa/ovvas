import 'package:flutter/foundation.dart';

import '../../domain/subscription.dart';
import '../../l10n/app_localizations.dart';

/// One notification to show at a moment in time.
typedef ScheduledReminder = ({int id, DateTime at, String title, String body});

/// Schedules notifications. The store owns it and the screens reach it
/// through the store. This base version does nothing: it is used in tests and
/// on platforms without scheduled notifications.
class ReminderNotifications extends ChangeNotifier {
  /// False when the user has not allowed notifications.
  bool get allowed => true;

  /// False when the system may deliver reminders late (Android 14 and newer,
  /// until the user allows exact alarms).
  bool get exact => true;

  /// Opens the system screen where the user can allow exact alarms.
  Future<void> requestExact() async {}

  /// Asks for permission. Returns whether notifications are now allowed.
  Future<bool> requestPermission() async => true;

  /// Opens the system's notification settings for this app.
  Future<void> openSettings() async {}

  /// Makes the scheduled notifications match [wanted], which also lists
  /// reminders whose time has passed.
  Future<void> sync(List<ScheduledReminder> wanted) async {}

  /// Re-checks the permissions and schedules everything again.
  Future<void> refresh() async {}
}

/// Every enabled reminder of every subscription, past ones included.
List<ScheduledReminder> subscriptionReminders(List<Subscription> subscriptions, AppLocalizations l) => [
  for (final s in subscriptions)
    for (final r in s.reminders)
      (
        id: _reminderId('${s.id}|${r.name}|${s.reminderTime(r).millisecondsSinceEpoch}'),
        at: s.reminderTime(r),
        title: s.name,
        body: switch (r) {
          SubscriptionReminder.sevenDays => l.subscriptionExpiresInDays(7),
          SubscriptionReminder.threeDays => l.subscriptionExpiresInDays(3),
          SubscriptionReminder.oneDay => l.subscriptionExpiresInDays(1),
          SubscriptionReminder.oneHour => l.subscriptionExpiresInHour,
          SubscriptionReminder.atExpiry => l.subscriptionHasExpired,
        },
      ),
];

/// A 31-bit id (FNV-1a) that stays the same between app starts, which
/// [String.hashCode] does not promise. It includes the time, so a reminder
/// that moves gets a new id and the old one is cancelled.
int _reminderId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
