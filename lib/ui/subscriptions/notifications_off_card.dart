import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/theme/habit_palette.dart';
import '../common/components.dart';

/// Says that reminders can't be shown, or can be late, with a button to fix it.
class NotificationsOffCard extends StatelessWidget {
  const NotificationsOffCard({super.key}) : _late = false;

  const NotificationsOffCard.late({super.key}) : _late = true;

  final bool _late;

  Future<void> _turnOn(BuildContext context) async {
    final l = context.l10n;
    final notifications = context.store.notifications;
    if (await notifications.requestPermission() || !context.mounted) return;
    // After a refusal the system no longer asks, so only its settings help.
    context.showSnack(
      l.notificationsOffTitle,
      actionLabel: l.openSettings,
      onAction: notifications.openSettings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(_late ? Icons.alarm_rounded : Icons.notifications_off_outlined, Accent.amber),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _late ? l.exactTimingTitle : l.notificationsOffTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _late ? l.exactTimingBody : l.notificationsOffBody,
            style: TextStyle(color: c.textSecondary, fontSize: 14),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: _late ? context.store.notifications.requestExact : () => _turnOn(context),
              child: Text(_late ? l.allow : l.turnOnNotifications),
            ),
          ),
        ],
      ),
    );
  }
}
