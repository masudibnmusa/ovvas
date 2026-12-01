import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'reminder_notifications.dart';

/// Real notifications on Android and iOS, none elsewhere.
Future<ReminderNotifications> createNotifications() async {
  final supported = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  if (!supported) return ReminderNotifications();
  final notifications = DeviceNotifications();
  try {
    await notifications.init();
  } catch (e, s) {
    // The app works without notifications, so never block startup.
    debugPrint('Setting up notifications failed: $e\n$s');
    return ReminderNotifications();
  }
  return notifications;
}

/// The system delivers these even when the app is closed.
class DeviceNotifications extends ReminderNotifications {
  DeviceNotifications({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final _plugin = FlutterLocalNotificationsPlugin();

  // shortcut: iOS keeps at most 64, so later ones wait until the app is next
  // opened; move to a push service if people track more than that.
  static const _maxScheduled = 60;

  /// How late the system may deliver a reminder. Until then a reminder whose
  /// time has passed is left alone instead of being cancelled.
  static const _deliveryWindow = Duration(hours: 1);

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'subscriptions',
      'Subscription reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  bool _allowed = true;
  bool _exact = true;
  List<ScheduledReminder>? _wanted;

  /// Updates run one after another, so two never mix.
  Future<void> _work = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  @override
  bool get allowed => _allowed;
  @override
  bool get exact => _exact;

  Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Permission is asked for later, when the user turns reminders on.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    await _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final allowed =
        await _android?.areNotificationsEnabled() ?? (await _ios?.checkPermissions())?.isEnabled ?? false;
    // iOS is always exact.
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    if (allowed == _allowed && exact == _exact) return;
    _allowed = allowed;
    _exact = exact;
    notifyListeners();
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await _android?.requestNotificationsPermission();
      await _ios?.requestPermissions(alert: true, sound: true);
    } catch (e) {
      debugPrint('Asking for notification permission failed: $e');
    }
    await refresh();
    return _allowed;
  }

  @override
  Future<void> requestExact() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('Asking for exact alarms failed: $e');
    }
    await refresh();
  }

  @override
  Future<void> openSettings() async {
    try {
      await _plugin.openAppNotificationSettings();
    } catch (e) {
      debugPrint('Opening notification settings failed: $e');
    }
  }

  @override
  Future<void> sync(List<ScheduledReminder> wanted) {
    // Called on every store change, most of which do not touch reminders.
    if (listEquals(wanted, _wanted)) return _work;
    _wanted = wanted;
    return _run(() => _apply(wanted));
  }

  @override
  Future<void> refresh() => _run(() async {
    await _checkPermissions();
    final wanted = _wanted;
    if (wanted != null) await _apply(wanted);
  });

  Future<void> _run(Future<void> Function() job) => _work = _work.then((_) => job()).catchError((Object e, StackTrace s) {
    debugPrint('Updating reminders failed: $e\n$s');
  });

  Future<void> _apply(List<ScheduledReminder> wanted) async {
    final now = _clock();
    final upcoming = wanted.where((r) => r.at.isAfter(now)).toList()..sort((a, b) => a.at.compareTo(b.at));
    final next = upcoming.take(_maxScheduled).toList();
    final keep = {
      for (final r in next) r.id,
      for (final r in wanted)
        if (!r.at.isAfter(now) && r.at.isAfter(now.subtract(_deliveryWindow))) r.id,
    };
    for (final p in await _plugin.pendingNotificationRequests()) {
      if (!keep.contains(p.id)) await _plugin.cancel(id: p.id);
    }

    for (final r in next) {
      try {
        // Scheduling an id again replaces it, so a reminder never shows twice.
        await _plugin.zonedSchedule(
          id: r.id,
          title: r.title,
          body: r.body,
          scheduledDate: tz.TZDateTime.from(r.at, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: _exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        debugPrint('Scheduling a reminder failed: $e');
      }
    }
  }
}
