import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/theme/habit_palette.dart';
import '../../domain/subscription.dart';
import '../common/components.dart';
import '../common/format.dart';
import '../common/motion.dart';
import '../routes.dart';
import 'notifications_off_card.dart';

/// Subscriptions with their expiry dates. The next to expire comes first,
/// expired ones last.
class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen> {
  /// Keeps the remaining time and status current while the app is open.
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final l = context.l10n;
    final now = store.now();
    final all = [...store.subscriptions]..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    final subscriptions = [
      ...all.where((s) => !s.isExpiredAt(now)),
      ...all.reversed.where((s) => s.isExpiredAt(now)),
    ];
    final wantsReminders = subscriptions.any((s) => s.reminders.isNotEmpty);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.paddingOf(context).bottom + 24),
        children: staggered([
          Semantics(
            header: true,
            child: Text(l.subscriptionReminder, style: Theme.of(context).textTheme.headlineSmall),
          ),
          const SizedBox(height: 4),
          Text(l.subscriptionsSubtitle, style: TextStyle(color: context.colors.textSecondary)),
          const SizedBox(height: 16),
          if (wantsReminders && !store.notifications.allowed) ...[
            const NotificationsOffCard(),
            const SizedBox(height: 16),
          ],
          if (subscriptions.isEmpty)
            EmptyState(
              icon: Icons.event_repeat_rounded,
              title: l.noSubscriptionsTitle,
              message: l.noSubscriptionsBody,
              actionLabel: l.addSubscription,
              onAction: () => openSubscriptionForm(context),
            )
          else ...[
            FilledButton.icon(
              onPressed: () => openSubscriptionForm(context),
              icon: const Icon(Icons.add_rounded),
              label: Text(l.addSubscription),
            ),
            const SizedBox(height: 16),
            for (final s in subscriptions)
              Padding(
                key: ValueKey(s.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: _SubscriptionCard(s, now: now),
              ),
          ],
        ]),
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard(this.subscription, {required this.now});

  final Subscription subscription;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = subscription;
    final l = context.l10n;
    final c = context.colors;
    final expired = s.isExpiredAt(now);
    final status = accentTint(context, expired ? Accent.coral : Accent.green);
    final days = s.daysLeft(now);
    final hours = s.hoursLeft(now);
    final remaining = expired
        ? l.statusExpired
        : days > 0
        ? l.daysLeft(days)
        : hours > 0
        ? l.hoursLeft(hours)
        : l.underHourLeft;
    final validity = [
      if (s.years > 0) l.validityYears(s.years),
      if (s.months > 0) l.validityMonths(s.months),
      if (s.days > 0) l.validityDays(s.days),
    ].join(', ');

    return AppCard(
      onTap: () => openSubscriptionForm(context, subscription: s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.name, style: Theme.of(context).textTheme.titleMedium)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: ShapeDecoration(shape: const StadiumBorder(), color: status.background),
                child: Text(
                  expired ? l.statusExpired : l.statusActive,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: status.foreground),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final (label, value) in [
            (l.purchaseDate, formatFullDate(context, s.purchaseDate)),
            (l.validity, validity),
            (l.expiryDate, formatFullDate(context, s.expiryDate)),
            (l.remainingTime, remaining),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(label, style: TextStyle(color: c.textSecondary, fontSize: 14))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      value,
                      textAlign: TextAlign.end,
                      style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
