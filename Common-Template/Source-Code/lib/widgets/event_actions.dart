import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/booking_link.dart';
import '../services/notification_service.dart';

enum EventMenuAction { edit, copyLink, delete }

/// Asks for confirmation, deletes [event] and offers an Undo snackbar.
///
/// Returns `true` when the event was removed. Kept in one place so the event
/// editor, card menu, right-click menu and long-press menu all behave the same.
Future<bool> confirmAndDeleteEvent(
  BuildContext context,
  CalendarEvent event,
) async {
  final colors = context.colors;
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Text(
        event.isRecurring ? 'Delete this series?' : 'Delete this event?',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
      content: Text(
        event.isRecurring
            ? '“${event.title}” repeats. All occurrences will be removed from your calendar. You can undo right after.'
            : '“${event.title}” will be removed from your calendar. You can undo right after.',
        style: TextStyle(
          fontSize: 13.5,
          height: 1.5,
          fontWeight: FontWeight.w500,
          color: colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.danger,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 40),
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  final controller = context.read<CalendarController>();
  if (controller.eventById(event.id) == null) return false;
  final messenger = ScaffoldMessenger.of(context);
  controller.deleteEvent(event.id);
  final reminderCancelled =
      await NotificationServiceImpl.instance.cancelEventReminder(event.id);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        event.isRecurring ? 'Event series deleted' : 'Event deleted',
      ),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          controller.addEvent(event);
          await NotificationServiceImpl.instance.scheduleEventReminder(event);
        },
      ),
    ),
  );
  if (!reminderCancelled) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Event deleted, but its local reminder could not be cancelled.',
        ),
        duration: Duration(seconds: 4),
      ),
    );
  }
  return true;
}

/// Shows the shared Edit / Delete menu for [event].
///
/// [position] is the global anchor point (for example the bottom-right of the
/// three-dot button, the mouse pointer, or a long-press location). When
/// [alignRight] is true the menu opens with its right edge at that point.
Future<void> showEventActionMenu(
  BuildContext context,
  CalendarEvent event, {
  required VoidCallback onEdit,
  Offset? position,
  bool alignRight = false,
}) async {
  final controller = context.read<CalendarController>();
  final colors = context.colors;
  final category = controller.categoryById(event.categoryId);
  final connection = controller.connectionForEvent(event);
  final accent = controller.colorForEvent(event);
  final fg = context.categoryForeground(accent);
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  if (overlay == null) return;

  const menuWidth = 236.0;
  final anchor =
      position ?? Offset(overlay.size.width / 2, overlay.size.height / 2);
  final anchorRect = alignRight
      ? Rect.fromLTWH(anchor.dx - menuWidth, anchor.dy + 4, menuWidth, 0)
      : Rect.fromLTWH(anchor.dx, anchor.dy + 4, 0, 0);

  final selected = await showMenu<EventMenuAction>(
    context: context,
    position: RelativeRect.fromRect(anchorRect, Offset.zero & overlay.size),
    color: colors.surface,
    surfaceTintColor: Colors.transparent,
    elevation: 14,
    constraints: const BoxConstraints(minWidth: menuWidth, maxWidth: 284),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: colors.border),
    ),
    items: <PopupMenuEntry<EventMenuAction>>[
      PopupMenuItem<EventMenuAction>(
        enabled: false,
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: context.isDark ? 0.24 : 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(controller.iconForEvent(event), size: 17, color: fg),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (event.isRecurring) ...[
                        Icon(
                          Icons.repeat_rounded,
                          size: 11,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                        child: Text(
                          switch ((event.isRecurring, connection != null)) {
                            (true, true) =>
                              '${category.name} · ${connection!.name} · Repeats',
                            (true, false) => '${category.name} · Repeats',
                            (false, true) =>
                              '${category.name} · ${connection!.name}',
                            (false, false) => category.name,
                          },
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const PopupMenuDivider(height: 1),
      PopupMenuItem<EventMenuAction>(
        value: EventMenuAction.edit,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Icon(Icons.edit_outlined, size: 17, color: colors.textSecondary),
            const SizedBox(width: 10),
            Text(
              'Edit event',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            PopupMenuItem<EventMenuAction>(
              value: EventMenuAction.copyLink,
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.link_rounded,
                    size: 17,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Copy booking link',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem<EventMenuAction>(
        value: EventMenuAction.delete,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            Icon(Icons.delete_outline_rounded, size: 17, color: colors.danger),
            const SizedBox(width: 10),
            Text(
              'Delete event',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.danger,
              ),
            ),
          ],
        ),
      ),
    ],
  );
  if (selected == null || !context.mounted) return;

  switch (selected) {
    case EventMenuAction.edit:
      onEdit();
    case EventMenuAction.copyLink:
      await Clipboard.setData(
        ClipboardData(text: bookingLinkForEvent(event)),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Booking link copied'),
          duration: Duration(seconds: 2),
        ),
      );
    case EventMenuAction.delete:
      await confirmAndDeleteEvent(context, event);
  }
}

/// Small three-dot button with a discoverable Edit / Delete menu, used on
/// rich event cards.
class EventActionsButton extends StatelessWidget {
  const EventActionsButton({
    super.key,
    required this.event,
    required this.onEdit,
    this.size = 28,
    this.iconSize = 18,
  });

  final CalendarEvent event;
  final VoidCallback onEdit;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Event options',
      child: Semantics(
        button: true,
        label: 'Event options for ${event.title}',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: Builder(
            builder: (buttonContext) => InkWell(
              key: Key('event-actions-${event.id}'),
              customBorder: const CircleBorder(),
              hoverColor: colors.textPrimary.withValues(alpha: 0.06),
              splashColor: colors.primary.withValues(alpha: 0.08),
              onTap: () {
                final box = buttonContext.findRenderObject() as RenderBox?;
                final overlay =
                    Overlay.of(buttonContext).context.findRenderObject()
                        as RenderBox?;
                if (box == null || overlay == null) return;
                final bottomRight = box.localToGlobal(
                  Offset(box.size.width, box.size.height),
                  ancestor: overlay,
                );
                showEventActionMenu(
                  buttonContext,
                  event,
                  onEdit: onEdit,
                  position: bottomRight,
                  alignRight: true,
                );
              },
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: iconSize,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Adds a desktop-style right-click menu to compact event surfaces (month
/// pills, timeline blocks, upcoming rows) that are too small for a three-dot
/// button. Primary taps still go straight to editing.
class EventContextMenuRegion extends StatelessWidget {
  const EventContextMenuRegion({
    super.key,
    required this.event,
    required this.onEdit,
    required this.child,
  });

  final CalendarEvent event;
  final VoidCallback onEdit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTapDown: (details) => showEventActionMenu(
        context,
        event,
        onEdit: onEdit,
        position: details.globalPosition,
      ),
      child: child,
    );
  }
}
