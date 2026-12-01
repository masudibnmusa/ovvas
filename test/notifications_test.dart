import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovvas/data/notifications/device_notifications.dart';
import 'package:ovvas/data/notifications/reminder_notifications.dart';
import 'package:ovvas/domain/subscription.dart';
import 'package:ovvas/l10n/app_localizations_en.dart';

/// Runs the real plugin against a stand-in for the Android side.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final l = AppLocalizationsEn();
  var now = DateTime(2026, 12, 14, 9);
  var enabled = true;
  var exact = false;
  late Map<int, Map<Object?, Object?>> pending;
  late DeviceNotifications notifications;

  setUp(() async {
    now = DateTime(2026, 12, 14, 9);
    enabled = true;
    exact = false;
    pending = {};
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments;
      switch (call.method) {
        case 'initialize':
          return true;
        case 'areNotificationsEnabled':
          return enabled;
        case 'requestNotificationsPermission':
          return enabled = true;
        case 'canScheduleExactNotifications':
          return exact;
        case 'requestExactAlarmsPermission':
          return exact = true;
        case 'pendingNotificationRequests':
          return [
            for (final id in pending.keys) {'id': id, 'title': '', 'body': '', 'payload': ''},
          ];
        case 'cancel':
          pending.remove((args as Map)['id']);
          return null;
        case 'zonedSchedule':
          pending[(args as Map)['id'] as int] = args;
          return null;
      }
      return null;
    });
    notifications = DeviceNotifications(clock: () => now);
    await notifications.init();
  });

  Subscription sub({int months = 1, Set<SubscriptionReminder>? reminders, String id = 'a'}) => Subscription(
    id: id,
    name: 'ChatGPT Plus',
    purchaseDate: DateTime(2026, 11, 26),
    months: months,
    reminders: reminders ?? SubscriptionReminder.values.toSet(),
  );
  Future<void> sync(List<Subscription> subs) => notifications.sync(subscriptionReminders(subs, l));
  List<String> bodies() => [for (final p in pending.values) p['body'] as String]..sort();

  test('schedules only the chosen reminders, at the right moment', () async {
    await sync([
      sub(reminders: {SubscriptionReminder.sevenDays, SubscriptionReminder.oneHour}),
    ]);
    expect(bodies(), ['Expires in 1 hour', 'Expires in 7 days']);
    final hour = pending.values.firstWhere((p) => p['body'] == 'Expires in 1 hour');
    final utc = DateTime.parse('${hour['scheduledDateTime']}Z');
    expect(utc.isAtSameMomentAs(DateTime(2026, 12, 26, 23)), isTrue);
    expect(hour['timeZoneName'], 'Etc/UTC');
  });

  test('skips reminders whose time has passed', () async {
    now = DateTime(2026, 12, 25);
    await sync([sub()]);
    expect(bodies(), ['Expires in 1 day', 'Expires in 1 hour', 'This subscription has expired']);
  });

  test('editing replaces the old schedule, deleting cancels it', () async {
    await sync([sub()]);
    final before = pending.keys.toSet();
    expect(before, hasLength(5));

    await sync([sub(months: 2)]);
    expect(pending, hasLength(5));
    expect(pending.keys.toSet().intersection(before), isEmpty);

    await sync([sub(months: 2, reminders: {})]);
    expect(pending, isEmpty);

    await sync([sub(), sub(id: 'b')]);
    expect(pending, hasLength(10));
    await sync([sub()]);
    expect(pending.keys.toSet(), before);
    await sync([]);
    expect(pending, isEmpty);
  });

  test('a reminder the system is about to deliver late is kept, an old one is not', () async {
    await sync([sub(reminders: {SubscriptionReminder.sevenDays})]);
    now = DateTime(2026, 12, 20, 0, 30);
    await notifications.refresh();
    expect(pending, hasLength(1));
    now = DateTime(2026, 12, 20, 2);
    await notifications.refresh();
    expect(pending, isEmpty);
  });

  test('allowing exact alarms reschedules reminders to be on time', () async {
    Set<Object?> modes() => {
      for (final p in pending.values) (p['platformSpecifics'] as Map)['scheduleMode'],
    };
    await sync([sub()]);
    expect(notifications.exact, isFalse);
    expect(modes(), {'inexactAllowWhileIdle'});
    await notifications.requestExact();
    expect(notifications.exact, isTrue);
    expect(pending, hasLength(5));
    expect(modes(), {'exactAllowWhileIdle'});
  });

  test('notices when permission is missing and when it is granted', () async {
    enabled = false;
    await notifications.refresh();
    expect(notifications.allowed, isFalse);
    expect(await notifications.requestPermission(), isTrue);
    expect(notifications.allowed, isTrue);
  });
}
