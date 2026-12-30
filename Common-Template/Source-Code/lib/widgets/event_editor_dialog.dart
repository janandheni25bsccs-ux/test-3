import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../models/calendar_connection.dart';
import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import '../utils/booking_link.dart';
import 'event_actions.dart';
import '../services/notification_service.dart';

/// Opens the responsive create/edit experience: a bottom sheet on phones and
/// a centred dialog on tablet/desktop.
Future<void> showEventEditor(
  BuildContext context, {
  CalendarEvent? event,
  DateTime? initialDate,
  TimeOfDay? initialStart,
  TimeOfDay? initialEnd,
  String? initialTitle,
}) {
  final size = MediaQuery.sizeOf(context);
  final isPhone = size.width < 640;

  if (isPhone) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.52),
      elevation: 0,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        return AnimatedPadding(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: Padding(
            padding: EdgeInsets.only(top: media.padding.top + 22),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              child: _EventEditorSheet(
                event: event,
                initialDate: initialDate,
                initialStart: initialStart,
                initialEnd: initialEnd,
                initialTitle: initialTitle,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                showBorder: false,
              ),
            ),
          ),
        );
      },
    );
  }

  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (dialogContext) {
      final media = MediaQuery.of(dialogContext);
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: math.max(24, media.padding.top + 12),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 560,
            maxHeight: media.size.height - 64,
          ),
          child: _EventEditorSheet(
            event: event,
            initialDate: initialDate,
            initialStart: initialStart,
            initialEnd: initialEnd,
            initialTitle: initialTitle,
            borderRadius: BorderRadius.circular(26),
            showBorder: true,
          ),
        ),
      );
    },
  );
}

class _EventEditorSheet extends StatefulWidget {
  const _EventEditorSheet({
    required this.event,
    required this.initialDate,
    required this.initialStart,
    required this.initialEnd,
    required this.initialTitle,
    required this.borderRadius,
    required this.showBorder,
  });

  final CalendarEvent? event;
  final DateTime? initialDate;
  final TimeOfDay? initialStart;
  final TimeOfDay? initialEnd;
  final String? initialTitle;
  final BorderRadius borderRadius;
  final bool showBorder;

  @override
  State<_EventEditorSheet> createState() => _EventEditorSheetState();
}

class _EventEditorSheetState extends State<_EventEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _timingKey = GlobalKey();
  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _notesController;

  late DateTime _startDate;
  late DateTime _endDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _allDay;
  late String _categoryId;
  late Recurrence _recurrence;
  late int? _reminderMinutes;
  String? _dateTimeError;

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final controller = context.read<CalendarController>();
    final event = widget.event;

    _titleController = TextEditingController(
      text: event?.title ?? widget.initialTitle ?? '',
    );
    _locationController = TextEditingController(text: event?.location ?? '');
    _notesController = TextEditingController(text: event?.description ?? '');

    if (event != null) {
      _allDay = event.allDay;
      _startDate = dateOnly(event.start);
      _endDate = event.allDay
          ? addDays(dateOnly(event.end), -1)
          : dateOnly(event.end);
      if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      _startTime = event.allDay
          ? const TimeOfDay(hour: 9, minute: 0)
          : timeOfDayFromDate(event.start);
      _endTime = event.allDay
          ? const TimeOfDay(hour: 10, minute: 0)
          : timeOfDayFromDate(event.end);
      _categoryId = controller.categories.any((c) => c.id == event.categoryId)
          ? event.categoryId
          : controller.categories.first.id;
      _recurrence = event.recurrence;
      _reminderMinutes = event.reminderMinutes;
    } else {
      _allDay = false;
      final date = dateOnly(widget.initialDate ?? controller.selectedDate);
      _startDate = date;
      if (widget.initialStart != null) {
        _startTime = widget.initialStart!;
        if (widget.initialEnd != null) {
          _endTime = widget.initialEnd!;
          _endDate = date;
          if (_minutes(_endTime) <= _minutes(_startTime)) {
            final overflow = _minutes(_endTime) - _minutes(_startTime) + 1440;
            _endDate = addDays(date, overflow ~/ (24 * 60));
          }
        } else {
          final suggested = _plusHour(date, _startTime);
          _endDate = suggested.date;
          _endTime = suggested.time;
        }
      } else {
        final now = controller.now();
        final isToday = isSameDay(date, controller.today);
        if (isToday && now.hour < 22) {
          _startTime = TimeOfDay(hour: now.hour + 1, minute: 0);
        } else {
          _startTime = const TimeOfDay(hour: 9, minute: 0);
        }
        final suggested = _plusHour(date, _startTime);
        _endDate = suggested.date;
        _endTime = suggested.time;
      }
      _categoryId = controller.categories.first.id;
      _recurrence = Recurrence.none;
      _reminderMinutes = null;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  static int _minutes(TimeOfDay time) => time.hour * 60 + time.minute;

  /// Human-friendly wording for the first clash, e.g. `Overlaps “Product
  /// sync” (10:00 AM – 10:45 AM).` A date is included when the clash is on a
  /// different day than the event being edited (common for repeats).
  static String _overlapMessage(
    List<EventOccurrence> conflicts, {
    required DateTime candidateStart,
    required bool use24Hour,
  }) {
    final first = conflicts.first;
    final range = formatTimeRange(first.start, first.end, use24Hour: use24Hour);
    final day = isSameDay(first.start, candidateStart)
        ? ''
        : ' on ${mediumDateLabel(first.start)}';
    final others = conflicts.length - 1;
    final more = others > 0 ? ' and $others more' : '';
    return 'Overlaps “${first.event.title}”$day ($range)$more.';
  }

  static ({DateTime date, TimeOfDay time}) _plusHour(
    DateTime date,
    TimeOfDay start,
  ) {
    final total = _minutes(start) + 60;
    final extraDays = total ~/ (24 * 60);
    final minuteOfDay = total % (24 * 60);
    return (
      date: addDays(dateOnly(date), extraDays),
      time: TimeOfDay(hour: minuteOfDay ~/ 60, minute: minuteOfDay % 60),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final controller = context.read<CalendarController>();
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: isStart ? firstDate : _startDate,
      lastDate: lastDate,
      helpText: isStart ? 'Select start date' : 'Select end date',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          datePickerTheme: Theme.of(context).datePickerTheme
              .copyWith(backgroundColor: context.colors.surface),
        ),
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(alwaysUse24HourFormat: controller.use24Hour),
          child: child!,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = dateOnly(picked);
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = dateOnly(picked);
        if (_endDate.isBefore(_startDate)) _startDate = _endDate;
      }
      _dateTimeError = null;
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    final controller = context.read<CalendarController>();
    final initial = isStart ? _startTime : _endTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Select start time' : 'Select end time',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(alwaysUse24HourFormat: controller.use24Hour),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
        final start = combineDateAndTime(_startDate, _startTime);
        var end = combineDateAndTime(_endDate, _endTime);
        if (!end.isAfter(start)) {
          // Keep the range valid by moving the end forward by an hour.
          final adjusted = _plusHour(_endDate, _startTime);
          _endDate = adjusted.date;
          _endTime = adjusted.time;
          end = combineDateAndTime(_endDate, _endTime);
        }
      } else {
        _endTime = picked;
      }
      _dateTimeError = null;
    });
  }

  /// Shows a timing problem inside the date & time card and brings that card
  /// into view if the sheet is scrolled away or partly off-screen.
  void _showTimingError(String message) {
    setState(() {
      _dateTimeError = message;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final timingContext = _timingKey.currentContext;
      if (!mounted || timingContext == null) return;
      Scrollable.ensureVisible(
        timingContext,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _save() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    FocusScope.of(context).unfocus();
    final controller = context.read<CalendarController>();

    final DateTime start;
    final DateTime end;
    if (_allDay) {
      start = dateOnly(_startDate);
      end = addDays(dateOnly(_endDate), 1);
    } else {
      start = combineDateAndTime(_startDate, _startTime);
      end = combineDateAndTime(_endDate, _endTime);
      if (!end.isAfter(start)) {
        _showTimingError('End time must be after the start time.');
        return;
      }
    }

    final existing = widget.event;
    final timestamp = controller.now();
    final event = CalendarEvent(
      id: existing?.id ?? controller.newId('event'),
      title: _titleController.text.trim(),
      description: _notesController.text.trim(),
      location: _locationController.text.trim(),
      start: start,
      end: end,
      allDay: _allDay,
      categoryId: _categoryId,
      recurrence: _recurrence,
      reminderMinutes: _reminderMinutes,
      connectionId: existing?.connectionId,
      createdAt: existing?.createdAt ?? timestamp,
      updatedAt: timestamp,
    );

    final conflicts = controller.conflictsForEvent(event);
    if (conflicts.isNotEmpty) {
      _showTimingError(
        _overlapMessage(
          conflicts,
          candidateStart: event.start,
          use24Hour: controller.use24Hour,
        ),
      );
      return;
    }

    if (existing != null) {
      controller.updateEvent(event);
    } else {
      controller.addEvent(event);
    }

    bool localReminderOk = true;
    if (event.reminderMinutes != null) {
      await NotificationServiceImpl.instance.requestPermission();
      localReminderOk =
          await NotificationServiceImpl.instance.scheduleEventReminder(event);
    } else {
      localReminderOk =
          await NotificationServiceImpl.instance.cancelEventReminder(event.id);
    }
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(existing != null ? 'Event updated' : 'Event created'),
        duration: const Duration(seconds: 2),
      ),
    );
    if (!localReminderOk) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Event saved, but the local reminder could not be scheduled.',
          ),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final existing = widget.event;
    if (existing == null) return;
    final deleted = await confirmAndDeleteEvent(context, existing);
    if (!deleted || !mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _copyBookingLink() async {
    final event = widget.event;
    if (event == null) return;
    await Clipboard.setData(
      ClipboardData(text: bookingLinkForEvent(event)),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Booking link copied'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final controller = context.watch<CalendarController>();
    final width = MediaQuery.sizeOf(context).width;
    final isPhone = width < 640;
    final category = controller.categoryById(_categoryId);
    final sourceConnection = _isEditing
        ? controller.connectionForEvent(widget.event!)
        : null;
    final accent = sourceConnection?.color ?? category.color;
    final fg = context.categoryForeground(accent);
    final formHorizontal = isPhone ? 20.0 : 24.0;

    final double screenHeight = MediaQuery.sizeOf(context).height;
    final double maxSheetHeight = isPhone
        ? math.max(360, screenHeight - MediaQuery.paddingOf(context).top - 22)
        : screenHeight - 64;

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: widget.borderRadius,
        side: widget.showBorder
            ? BorderSide(color: colors.border)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: EdgeInsets.fromLTRB(
                formHorizontal,
                isPhone ? 18 : 20,
                14,
                10,
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: !_isEditing ? Brand.primaryGradient : null,
                      color: _isEditing
                          ? accent.withValues(
                              alpha: context.isDark ? 0.24 : 0.14,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      sourceConnection?.provider.icon ?? category.icon,
                      size: 20,
                      color: !_isEditing ? Colors.white : fg,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isEditing ? 'Edit event' : 'New event',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.35,
                            height: 1.2,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isEditing
                              ? 'Update the details or timing'
                              : 'Make room for something good',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _CloseButton(onTap: () => Navigator.of(context).pop()),
                ],
              ),
            ),
            // Scrollable form
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  formHorizontal,
                  4,
                  formHorizontal,
                  10,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sourceConnection != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              sourceConnection.color.withValues(
                                alpha: context.isDark ? 0.20 : 0.10,
                              ),
                              colors.surface,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: sourceConnection.color.withValues(
                                alpha: context.isDark ? 0.38 : 0.24,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                sourceConnection.provider.icon,
                                size: 17,
                                color: context.categoryForeground(
                                  sourceConnection.color,
                                ),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'From ${sourceConnection.name}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      '${sourceConnection.provider.label} · ${sourceConnection.account}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_isEditing && widget.event!.isRecurring) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primarySoft.withValues(
                              alpha: context.isDark ? 0.65 : 0.75,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: colors.primary.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Icon(
                                  Icons.repeat_rounded,
                                  size: 16,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'This is a repeating event (${widget.event!.recurrence.label.toLowerCase()}). Changes and deletes apply to the whole series.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const _FieldLabel('Title'),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _titleController,
                        autofocus: !isPhone && !_isEditing,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                          letterSpacing: -0.1,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'e.g. Design review',
                          prefixIcon: Icon(Icons.edit_outlined, size: 19),
                          filled: true,
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Give your event a title';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      const _FieldLabel('Calendar'),
                      const SizedBox(height: 7),
                      _MenuPicker<String>(
                        value: _categoryId,
                        items: [
                          for (final item in controller.categories)
                            _PickerItem<String>(
                              value: item.id,
                              label: item.name,
                              leading: _ColorDot(color: item.color),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          _categoryId = value;
                        }),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final repeat = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _FieldLabel('Repeat'),
                              const SizedBox(height: 7),
                              _MenuPicker<Recurrence>(
                                value: _recurrence,
                                items: [
                                  for (final option in Recurrence.values)
                                    _PickerItem<Recurrence>(
                                      value: option,
                                      label: option.label,
                                      leading: Icon(
                                        option == Recurrence.none
                                            ? Icons.arrow_right_alt_rounded
                                            : Icons.repeat_rounded,
                                        size: 17,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                ],
                                onChanged: (value) => setState(() {
                                  _recurrence = value;
                                  _dateTimeError = null;
                                }),
                              ),
                            ],
                          );
                          final reminder = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const _FieldLabel('Reminder'),
                              const SizedBox(height: 7),
                              _MenuPicker<int>(
                                value: _reminderMinutes ?? -1,
                                items: [
                                  for (final entry in reminderOptions.entries)
                                    _PickerItem<int>(
                                      value: entry.key ?? -1,
                                      label: entry.value,
                                      leading: Icon(
                                        entry.key == null
                                            ? Icons.notifications_off_outlined
                                            : Icons.notifications_none_rounded,
                                        size: 17,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                ],
                                onChanged: (value) => setState(() {
                                  _reminderMinutes = value == -1 ? null : value;
                                }),
                              ),
                            ],
                          );
                          if (constraints.maxWidth < 380) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                repeat,
                                const SizedBox(height: 14),
                                reminder,
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: repeat),
                              const SizedBox(width: 12),
                              Expanded(child: reminder),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      const _FieldLabel('When'),
                      const SizedBox(height: 7),
                      _TimingCard(
                        key: _timingKey,
                        allDay: _allDay,
                        startDate: _startDate,
                        endDate: _endDate,
                        startTime: _startTime,
                        endTime: _endTime,
                        use24Hour: controller.use24Hour,
                        errorText: _dateTimeError,
                        onAllDayChanged: (value) => setState(() {
                          _allDay = value;
                          _dateTimeError = null;
                        }),
                        onPickStartDate: () => _pickDate(isStart: true),
                        onPickEndDate: () => _pickDate(isStart: false),
                        onPickStartTime: () => _pickTime(isStart: true),
                        onPickEndTime: () => _pickTime(isStart: false),
                      ),
                      const SizedBox(height: 16),
                      const _FieldLabel('Location'),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _locationController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Add a place or meeting link',
                          prefixIcon: Icon(Icons.place_outlined, size: 19),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _FieldLabel('Notes'),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: _notesController,
                        minLines: 3,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: colors.textPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Agenda, links, or little reminders…',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Footer
            Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    formHorizontal,
                    12,
                    formHorizontal,
                    isPhone ? 12 : 14,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final wideFooter = constraints.maxWidth >= 400;
                      return Row(
                        children: [
                          if (_isEditing)
                            if (wideFooter)
                              TextButton.icon(
                                onPressed: _delete,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Delete'),
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.danger,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                onPressed: _delete,
                                tooltip: 'Delete event',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 21,
                                ),
                                style: IconButton.styleFrom(
                                  foregroundColor: colors.danger,
                                  backgroundColor: colors.danger.withValues(
                                    alpha: 0.08,
                                  ),
                                  minimumSize: const Size(42, 42),
                                ),
                              ),
                          if (_isEditing)
                            if (wideFooter)
                              TextButton.icon(
                                onPressed: _copyBookingLink,
                                icon: const Icon(
                                  Icons.link_rounded,
                                  size: 18,
                                ),
                                label: const Text('Copy link'),
                                style: TextButton.styleFrom(
                                  foregroundColor: colors.primary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                              )
                            else
                              IconButton(
                                onPressed: _copyBookingLink,
                                tooltip: 'Copy booking link',
                                icon: const Icon(
                                  Icons.link_rounded,
                                  size: 21,
                                ),
                                style: IconButton.styleFrom(
                                  foregroundColor: colors.primary,
                                  backgroundColor: colors.primarySoft,
                                  minimumSize: const Size(42, 42),
                                ),
                              ),
                          const Spacer(),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                            ),
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: 8),
                          _GradientSaveButton(
                            label: _isEditing ? 'Save changes' : 'Create event',
                            onTap: _save,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: colors.textTertiary,
        height: 1.2,
      ),
    );
  }

}

class _GradientSaveButton extends StatelessWidget {
  const _GradientSaveButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: Brand.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: Brand.indigo.withValues(alpha: 0.24),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Close',
      child: Material(
        color: colors.surfaceMuted,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              Icons.close_rounded,
              size: 18,
              color: colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _PickerItem<T> {
  const _PickerItem({required this.value, required this.label, this.leading});

  final T value;
  final String label;
  final Widget? leading;
}

class _MenuPicker<T> extends StatelessWidget {
  const _MenuPicker({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<_PickerItem<T>> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final selected = items.firstWhere(
      (item) => item.value == value,
      orElse: () => items.first,
    );
    final radius = BorderRadius.circular(14);

    return PopupMenuButton<T>(
      initialValue: selected.value,
      onSelected: onChanged,
      tooltip: '',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 14,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      itemBuilder: (context) => [
        for (final item in items)
          PopupMenuItem<T>(
            value: item.value,
            height: 42,
            child: Row(
              children: [
                if (item.leading != null) ...[
                  SizedBox(width: 20, child: Center(child: item.leading)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: item.value == selected.value
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: item.value == selected.value
                          ? colors.primary
                          : colors.textPrimary,
                    ),
                  ),
                ),
                if (item.value == selected.value)
                  Icon(Icons.check_rounded, size: 17, color: colors.primary),
              ],
            ),
          ),
      ],
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: radius,
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            if (selected.leading != null) ...[
              SizedBox(width: 20, child: Center(child: selected.leading)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                selected.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimingCard extends StatelessWidget {
  const _TimingCard({
    super.key,
    required this.allDay,
    required this.startDate,
    required this.endDate,
    required this.startTime,
    required this.endTime,
    required this.use24Hour,
    required this.errorText,
    required this.onAllDayChanged,
    required this.onPickStartDate,
    required this.onPickEndDate,
    required this.onPickStartTime,
    required this.onPickEndTime,
  });

  final bool allDay;
  final DateTime startDate;
  final DateTime endDate;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final bool use24Hour;
  final String? errorText;
  final ValueChanged<bool> onAllDayChanged;
  final VoidCallback onPickStartDate;
  final VoidCallback onPickEndDate;
  final VoidCallback onPickStartTime;
  final VoidCallback onPickEndTime;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: colors.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  allDay ? 'All-day event' : 'Set the date & time',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                'All day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
              Switch.adaptive(
                value: allDay,
                onChanged: onAllDayChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: colors.primary,
                inactiveThumbColor: colors.surface,
                inactiveTrackColor: colors.borderStrong,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DateTimeRow(
            label: 'Starts',
            date: startDate,
            time: startTime,
            showTime: !allDay,
            use24Hour: use24Hour,
            onPickDate: onPickStartDate,
            onPickTime: onPickStartTime,
            dateTooltip: 'Change start date',
            timeTooltip: 'Change start time',
          ),
          const SizedBox(height: 8),
          _DateTimeRow(
            label: 'Ends',
            date: endDate,
            time: endTime,
            showTime: !allDay,
            use24Hour: use24Hour,
            onPickDate: onPickEndDate,
            onPickTime: onPickEndTime,
            dateTooltip: 'Change end date',
            timeTooltip: 'Change end time',
          ),
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 15,
                    color: colors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      errorText!,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.danger,
                      ),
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

class _DateTimeRow extends StatelessWidget {
  const _DateTimeRow({
    required this.label,
    required this.date,
    required this.time,
    required this.showTime,
    required this.use24Hour,
    required this.onPickDate,
    required this.onPickTime,
    required this.dateTooltip,
    required this.timeTooltip,
  });

  final String label;
  final DateTime date;
  final TimeOfDay time;
  final bool showTime;
  final bool use24Hour;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;
  final String dateTooltip;
  final String timeTooltip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: context.colors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 5,
          child: _PickerButton(
            icon: Icons.calendar_today_outlined,
            label: DateFormat('d MMM y').format(date),
            tooltip: dateTooltip,
            onTap: onPickDate,
          ),
        ),
        if (showTime) ...[
          const SizedBox(width: 7),
          Expanded(
            flex: 4,
            child: _PickerButton(
              icon: Icons.schedule_outlined,
              label: formatTimeOfDay(time, use24Hour: use24Hour),
              tooltip: timeTooltip,
              onTap: onPickTime,
            ),
          ),
        ],
      ],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(11);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: colors.primary.withValues(alpha: 0.05),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(icon, size: 15, color: colors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
