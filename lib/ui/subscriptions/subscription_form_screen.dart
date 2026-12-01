import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_scope.dart';
import '../../domain/dates.dart';
import '../../domain/subscription.dart';
import '../common/components.dart';
import '../common/dialogs.dart';
import '../common/format.dart';
import '../common/motion.dart';
import 'notifications_off_card.dart';

/// Add, edit or delete a subscription.
class SubscriptionFormScreen extends StatefulWidget {
  const SubscriptionFormScreen({super.key, this.subscription});

  /// Null when adding a new one.
  final Subscription? subscription;

  @override
  State<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends State<SubscriptionFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _years;
  late final TextEditingController _months;
  late final TextEditingController _days;
  late final Set<SubscriptionReminder> _reminders;

  /// Null until picked, which means today.
  DateTime? _purchased;
  bool _dirty = false;
  String? _nameError;
  bool _validityError = false;

  bool get _isEdit => widget.subscription != null;

  @override
  void initState() {
    super.initState();
    final s = widget.subscription;
    String number(int? n) => n == null || n == 0 ? '' : '$n';
    _name = TextEditingController(text: s?.name ?? '');
    _years = TextEditingController(text: number(s?.years));
    _months = TextEditingController(text: number(s?.months));
    _days = TextEditingController(text: number(s?.days));
    _reminders = {...(s?.reminders ?? SubscriptionReminder.values)};
    _purchased = s?.purchaseDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _years.dispose();
    _months.dispose();
    _days.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  /// What the form holds now. The expiry preview reads it before it is saved.
  Subscription _current(String id) => Subscription(
    id: id,
    name: _name.text.trim(),
    purchaseDate: _purchased ?? context.store.today,
    years: int.tryParse(_years.text) ?? 0,
    months: int.tryParse(_months.text) ?? 0,
    days: int.tryParse(_days.text) ?? 0,
    reminders: {..._reminders},
  );

  Future<void> _pickDate() async {
    final today = context.store.today;
    final current = _purchased ?? today;
    final first = DateTime(today.year - 20);
    final last = addDays(today, 3650);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      // The picker requires firstDate <= initialDate <= lastDate.
      firstDate: current.isBefore(first) ? current : first,
      lastDate: current.isAfter(last) ? current : last,
    );
    if (picked != null) _edit(() => _purchased = picked);
  }

  void _save() {
    final l = context.l10n;
    final store = context.store;
    final s = _current(widget.subscription?.id ?? store.newId());
    final noValidity = s.years + s.months + s.days == 0;
    if (s.name.isEmpty || noValidity) {
      setState(() {
        _nameError = s.name.isEmpty ? l.subscriptionNameRequired : null;
        _validityError = noValidity;
      });
      return;
    }
    store.saveSubscription(s);
    _dirty = false;
    context.showSnack(_isEdit ? l.habitUpdated : l.subscriptionAdded(s.name));
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final l = context.l10n;
    final s = widget.subscription!;
    final ok = await confirmAction(
      context,
      title: l.deleteSubscriptionTitle(s.name),
      message: l.deleteSubscriptionBody,
      confirmLabel: l.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final store = context.store;
    Navigator.of(context).popUntil((r) => r.isFirst);
    store.deleteSubscription(s.id);
  }

  Widget _numberField(TextEditingController controller, String label, int maxDigits) => Expanded(
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(maxDigits)],
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => _edit(() => _validityError = false),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = context.colors;
    final notifications = context.store.notifications;
    final current = _current('');
    final hasValidity = current.years + current.months + current.days > 0;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        final leave = await confirmAction(
          context,
          title: l.discardTitle,
          message: l.discardBody,
          confirmLabel: l.discard,
          destructive: true,
        );
        if (leave) {
          _dirty = false;
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_isEdit ? l.editSubscription : l.addSubscription)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: staggered([
            FieldLabel(l.subscriptionName),
            TextField(
              controller: _name,
              autofocus: !_isEdit,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: l.subscriptionNameHint, errorText: _nameError),
              onChanged: (_) => _edit(() => _nameError = null),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_rounded),
              title: Text(l.purchaseDate),
              subtitle: Text(formatFullDate(context, current.purchaseDate)),
              onTap: _pickDate,
            ),
            FieldLabel(l.validity),
            Row(
              children: [
                _numberField(_years, l.yearsLabel, 2),
                const SizedBox(width: 8),
                _numberField(_months, l.monthsLabel, 3),
                const SizedBox(width: 8),
                _numberField(_days, l.daysLabel, 4),
              ],
            ),
            if (_validityError)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(l.validityRequired, style: TextStyle(color: c.danger, fontSize: 12)),
                ),
              ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy_rounded),
              title: Text(l.expiryDate),
              subtitle: Text(
                hasValidity ? '${formatFullDate(context, current.expiryDate)}\n${l.expiryHint}' : '–',
              ),
            ),
            FieldLabel(l.reminders),
            if (_reminders.isNotEmpty && !(notifications.allowed && notifications.exact)) ...[
              notifications.allowed ? const NotificationsOffCard.late() : const NotificationsOffCard(),
              const SizedBox(height: 10),
            ],
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final r in SubscriptionReminder.values)
                    CheckboxListTile(
                      title: Text(switch (r) {
                        SubscriptionReminder.sevenDays => l.remindSevenDays,
                        SubscriptionReminder.threeDays => l.remindThreeDays,
                        SubscriptionReminder.oneDay => l.remindOneDay,
                        SubscriptionReminder.oneHour => l.remindOneHour,
                        SubscriptionReminder.atExpiry => l.remindAtExpiry,
                      }),
                      value: _reminders.contains(r),
                      onChanged: (on) => _edit(() => on! ? _reminders.add(r) : _reminders.remove(r)),
                    ),
                ],
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: c.danger),
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(l.deleteSubscription),
              ),
            ],
          ]),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(onPressed: _save, child: Text(_isEdit ? l.saveChanges : l.saveSubscription)),
          ),
        ),
      ),
    );
  }
}
