import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/calendar_controller.dart';

class ReminderMonitor extends StatefulWidget {
  const ReminderMonitor({super.key, required this.child});

  final Widget child;

  @override
  State<ReminderMonitor> createState() => _ReminderMonitorState();
}

class _ReminderMonitorState extends State<ReminderMonitor> {
  Timer? _timer;
  final Set<String> _shown = <String>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _check() {
    if (!mounted) return;
    final controller = context.read<CalendarController>();
    final now = controller.now();
    for (final event in controller.events) {
      final reminderMinutes = event.reminderMinutes;
      if (reminderMinutes == null) continue;
      final scheduled = event.start.subtract(
        Duration(minutes: reminderMinutes),
      );
      if (scheduled.isAfter(now) || !now.isBefore(event.start)) continue;
      final key =
          '${event.id}@${event.start.microsecondsSinceEpoch}@$reminderMinutes';
      if (_shown.contains(key)) continue;
      _shown.add(key);
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Reminder: ${event.title} starts at ${TimeOfDay.fromDateTime(event.start).format(context)}',
          ),
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    return widget.child;
  }
}
