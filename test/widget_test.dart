import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovvas/app/app.dart';
import 'package:ovvas/data/habit_store.dart';
import 'package:ovvas/data/notifications/reminder_notifications.dart';
import 'package:ovvas/data/sample_data.dart';
import 'package:ovvas/data/settings_controller.dart';
import 'package:ovvas/domain/dates.dart';
import 'package:ovvas/domain/habit.dart';
import 'package:ovvas/domain/subscription.dart';
import 'package:ovvas/ui/home_shell.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

// Wednesday, like the mockups.
final _now = DateTime(2026, 10, 21, 9, 30);

class _FakeLauncher extends UrlLauncherPlatform {
  final opened = <(String, PreferredLaunchMode)>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return true;
  }
}

/// Notifications the user has not allowed. Remembers what was last synced.
class _BlockedNotifications extends ReminderNotifications {
  List<ScheduledReminder> wanted = [];
  bool openedSettings = false;

  @override
  bool get allowed => false;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> openSettings() async => openedSettings = true;
  @override
  Future<void> sync(List<ScheduledReminder> wanted) async => this.wanted = wanted;
}

HabitStore _sampleStore() {
  final store = HabitStore(clock: () => _now, notifications: _BlockedNotifications());
  seedSampleData(store);
  // One active and one expired, with every kind of validity.
  for (final (i, year) in [2026, 2020].indexed) {
    store.saveSubscription(
      Subscription(
        id: 's$i',
        name: 'Video streaming family plan $i',
        purchaseDate: DateTime(year, 10),
        years: 1,
        months: 2,
        days: 15,
        reminders: SubscriptionReminder.values.toSet(),
      ),
    );
  }
  return store;
}

Future<void> _pumpApp(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.light,
  String lang = 'en',
  double width = 360,
  double textScale = 1.0,
  HabitStore? store,
}) async {
  // A tall surface so long lists are fully built and checked for overflow.
  tester.view.physicalSize = Size(width * 3, 2600 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final settings = SettingsController()
    ..themeMode = mode
    ..locale = Locale(lang)
    ..textScale = textScale;
  await tester.pumpWidget(OvvasApp(store: store ?? _sampleStore(), settings: settings));
  await tester.pumpAndSettle();
}

Finder _tab(IconData icon) => find.descendant(of: find.byType(OvvasNavBar), matching: find.byIcon(icon));

// tester.pageBack() looks for an English "Back" tooltip, so it fails in Bangla.
Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton));
  await tester.pumpAndSettle();
}

Future<void> _visitEverything(WidgetTester tester) async {
  // Today -> habit detail -> back
  await tester.tap(find.text('Drink water').first);
  await tester.pumpAndSettle();
  await _back(tester);

  // Add habit form
  await tester.tap(find.byType(FloatingActionButton));
  await tester.pumpAndSettle();
  await _back(tester);

  // Stats: week, then month
  await tester.tap(_tab(Icons.insights_outlined));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.chevron_left_rounded).first);
  await tester.pumpAndSettle();

  // Widgets: gallery, then the builder for every widget type
  await tester.tap(_tab(Icons.widgets_outlined));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.checklist_rounded).first);
  await tester.pumpAndSettle();
  final chips = find.byType(ChoiceChip);
  for (var i = 0; i < 6; i++) {
    await tester.tap(chips.at(i));
    await tester.pumpAndSettle();
  }
  await _back(tester);

  // Subscriptions: list with the notifications notice, then the edit form
  await tester.tap(_tab(Icons.event_repeat_outlined));
  await tester.pumpAndSettle();
  expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
  expect(find.byType(FilledButton), findsOneWidget);
  await tester.tap(find.text('Video streaming family plan 0'));
  await tester.pumpAndSettle();
  expect(find.byType(CheckboxListTile), findsNWidgets(5));
  await _back(tester);

  // Settings
  await tester.tap(_tab(Icons.settings_outlined));
  await tester.pumpAndSettle();

  // What we store -> full privacy policy -> close
  Finder inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);
  await tester.scrollUntilVisible(find.byIcon(Icons.shield_outlined), 300, scrollable: find.byType(Scrollable).first);
  // Bring it clear of the navigation bar before tapping.
  await tester.ensureVisible(find.byIcon(Icons.shield_outlined));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.shield_outlined));
  await tester.pumpAndSettle();
  expect(inSheet(find.byIcon(Icons.cloud_outlined)), findsOneWidget);
  final sheetList = inSheet(find.byType(Scrollable));
  await tester.scrollUntilVisible(inSheet(find.byIcon(Icons.policy_outlined)), 300, scrollable: sheetList);
  await tester.pumpAndSettle();
  await tester.tap(inSheet(find.byIcon(Icons.policy_outlined)));
  await tester.pumpAndSettle();
  expect(find.byType(BottomSheet), findsOneWidget);
  expect(inSheet(find.byIcon(Icons.cloud_outlined)), findsNothing);
  await tester.fling(inSheet(find.byType(ListView)), const Offset(0, -3000), 3000);
  await tester.pumpAndSettle();
  Navigator.of(tester.element(find.byType(BottomSheet))).pop();
  await tester.pumpAndSettle();
  expect(find.byType(BottomSheet), findsNothing);

  // About
  await tester.ensureVisible(find.byIcon(Icons.info_outline_rounded));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.info_outline_rounded));
  await tester.pumpAndSettle();
  expect(find.text('Ovvash'), findsOneWidget);
  expect(find.text('4.5.6'), findsOneWidget);
  await _back(tester);
}

void main() {
  // Not the real version, so a hardcoded one fails.
  setUp(() => PackageInfo.setMockInitialValues(
    appName: 'Ovvash',
    packageName: 'com.example.ovvas',
    version: '4.5.6',
    buildNumber: '7',
    buildSignature: '',
  ));

  group('Stats', () {
    test('streak skips skipped days and stops at a miss', () {
      final store = HabitStore(clock: () => _now);
      final today = store.today;
      final h = Habit(id: 'a', name: 'Walk', iconIndex: 0, colorIndex: 0, startDate: addDays(today, -10));
      store.addHabit(h);
      for (final d in [-1, -2, -3, -5]) {
        store.setValue(h, addDays(today, d), 1);
      }
      store.setSkipped(h, addDays(today, -4), true);

      final stats = store.stats;
      expect(stats.currentStreak(h), 4);
      expect(stats.bestStreak(h), 4);

      // Days -6..-1: one miss, four done, one skipped (excluded). Today is still open.
      final s = stats.habitStat(h, addDays(today, -6), today);
      expect(s.scheduled, 5);
      expect(s.done, 4);
    });

    test('count habits add a step per tap and undo below the target', () {
      final store = HabitStore(clock: () => _now);
      final h = Habit(
        id: 'w',
        name: 'Water',
        iconIndex: 0,
        colorIndex: 0,
        goalType: GoalType.count,
        target: 2,
        startDate: store.today,
      );
      store.addHabit(h);
      expect(store.toggle(h, store.today), isFalse);
      expect(store.toggle(h, store.today), isTrue);
      expect(store.entry('w', store.today)!.value, 2);
      store.toggle(h, store.today);
      expect(store.entry('w', store.today)!.value, 1);
    });
  });

  testWidgets('one tap checks a habit and a second tap undoes it', (tester) async {
    await _pumpApp(tester);
    expect(find.text('Good morning'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Mark Stretch as done'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Stretch is done. Tap to undo.'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Stretch is done. Tap to undo.'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Mark Stretch as done'), findsOneWidget);
  });

  testWidgets('sign out switches to local-only, sign in turns backup back on', (tester) async {
    await _pumpApp(tester);
    await tester.tap(_tab(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Saved on this phone only'), findsWidgets);
    expect(find.text('Sign out'), findsNothing);

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(find.text('Backed up just now'), findsWidgets);
  });

  testWidgets('About links to the Udvranto website in the browser', (tester) async {
    final launcher = _FakeLauncher();
    final original = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = original);

    await _pumpApp(tester);
    await tester.tap(_tab(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('About'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    expect(find.text('Developed by'), findsOneWidget);
    await tester.tap(find.text('Udvranto'));
    await tester.pumpAndSettle();
    expect(launcher.opened, [('https://www.udvranto.com/', PreferredLaunchMode.externalApplication)]);
  });

  testWidgets('add, edit and delete a subscription', (tester) async {
    var now = DateTime(2026, 12, 14, 9);
    final notifications = _BlockedNotifications();
    final store = HabitStore(clock: () => now, notifications: notifications);
    await _pumpApp(tester, store: store);
    await tester.tap(_tab(Icons.event_repeat_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add subscription'));
    await tester.pumpAndSettle();

    // Nothing filled in yet.
    await tester.tap(find.text('Save subscription'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the subscription name'), findsOneWidget);
    expect(find.text('Enter at least one year, month or day'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'ChatGPT Plus');
    await tester.enterText(find.byType(TextField).at(3), '12');
    await tester.pumpAndSettle();
    expect(find.textContaining('December 26, 2026'), findsOneWidget);
    await tester.tap(find.text('1 hour before expiration'));
    await tester.tap(find.text('Save subscription'));
    await tester.pumpAndSettle();
    expect(find.text('December 14, 2026'), findsOneWidget);
    expect(find.text('December 26, 2026'), findsOneWidget);
    expect(find.text('12 Days Left'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(notifications.wanted, hasLength(4));

    // Permission refused: offers the system settings.
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(notifications.openedSettings, isTrue);

    // The status follows the clock without any tap.
    now = DateTime(2026, 12, 26, 19);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('5 Hours Left'), findsOneWidget);
    now = DateTime(2026, 12, 27);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Expired'), findsNWidgets(2));
    expect(find.text('Active'), findsNothing);

    // Extending it makes it active again and moves its reminders.
    final before = notifications.wanted;
    await tester.tap(find.text('ChatGPT Plus'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '1');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('1 year, 12 days'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(notifications.wanted, hasLength(4));
    expect(notifications.wanted.first.id, isNot(before.first.id));

    // Deleting asks first.
    await tester.tap(find.text('ChatGPT Plus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete subscription'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.subscriptions, hasLength(1));
    await tester.tap(find.text('Delete subscription'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('No subscriptions yet'), findsOneWidget);
    expect(notifications.wanted, isEmpty);
  });

  testWidgets('empty state offers to add the first habit', (tester) async {
    await _pumpApp(tester, store: HabitStore(clock: () => _now));
    expect(find.text('Add your first habit'), findsOneWidget);
  });

  testWidgets('every screen renders: light, English', (tester) async {
    await _pumpApp(tester);
    await _visitEverything(tester);
  });

  testWidgets('every screen renders: dark, Bangla', (tester) async {
    await _pumpApp(tester, mode: ThemeMode.dark, lang: 'bn');
    expect(find.text('শুভ সকাল'), findsOneWidget);
    await _visitEverything(tester);
  });

  testWidgets('every screen renders: narrow phone with extra large text', (tester) async {
    await _pumpApp(tester, width: 320, textScale: 1.3);
    await _visitEverything(tester);
  });
}
