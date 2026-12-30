import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_event.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../utils/calendar_utils.dart';
import 'empty_state.dart';
import 'event_editor_dialog.dart';

class _SearchSelection {
  const _SearchSelection.event(CalendarEvent this.event) : createTitle = null;
  const _SearchSelection.create(String this.createTitle) : event = null;

  final CalendarEvent? event;
  final String? createTitle;
}

/// Global quick search. Typing filters events; selecting one opens it for
/// editing, and the query can always be turned into a new event.
Future<void> showSearchDialog(BuildContext context) async {
  final controller = context.read<CalendarController>();
  final selection = await showDialog<_SearchSelection>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (dialogContext) => _SearchDialog(controller: controller),
  );
  if (!context.mounted || selection == null) return;
  if (selection.createTitle != null) {
    await showEventEditor(
      context,
      initialTitle: selection.createTitle,
      initialDate: controller.today,
    );
  } else if (selection.event != null) {
    await showEventEditor(context, event: selection.event);
  }
}

class _SearchDialog extends StatefulWidget {
  const _SearchDialog({required this.controller});

  final CalendarController controller;

  @override
  State<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends State<_SearchDialog> {
  final TextEditingController _queryController = TextEditingController();

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _submit() {
    final query = _queryController.text.trim();
    if (query.isEmpty) return;
    final hits = widget.controller.search(query);
    if (hits.isNotEmpty) {
      Navigator.of(context).pop(_SearchSelection.event(hits.first.event));
    } else {
      Navigator.of(context).pop(_SearchSelection.create(query));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final media = MediaQuery.of(context);
    final query = _queryController.text.trim();
    final hits = widget.controller.search(query);
    final upNext = widget.controller.upNext;
    final radius = BorderRadius.circular(24);

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.fromLTRB(16, media.padding.top + 56, 16, 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: media.size.height * 0.72,
        ),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, size: 22, color: colors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _queryController,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _submit(),
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                          letterSpacing: -0.1,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search events, places, notes…',
                          filled: false,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintStyle: TextStyle(
                            color: colors.textTertiary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    if (_queryController.text.isNotEmpty)
                      _RoundIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Clear search',
                        onTap: () {
                          _queryController.clear();
                          setState(() {});
                        },
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceMuted,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: colors.border),
                      ),
                      child: Text(
                        'ESC',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: colors.border),
              Flexible(
                child: query.isEmpty
                    ? _buildIdle(context, upNext)
                    : _buildResults(context, query, hits),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sourceSuffix(CalendarEvent event) {
    final connection = widget.controller.connectionForEvent(event);
    return connection == null ? '' : ' · ${connection.name}';
  }

  Widget _buildIdle(BuildContext context, List<EventOccurrence> upNext) {
    final colors = context.colors;
    if (upNext.isEmpty) {
      return const SingleChildScrollView(
        child: EmptyState(
          icon: Icons.manage_search_rounded,
          title: 'Search your calendar',
          message: 'Find an event by title, place, note or calendar name.\nOr type something new and press Enter to create it.',
          compact: true,
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 14),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Text(
            'UP NEXT',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: colors.textTertiary,
            ),
          ),
        ),
        for (final occurrence in upNext)
          _SearchRow(
            accent: widget.controller.colorForEvent(occurrence.event),
            icon: widget.controller.iconForEvent(occurrence.event),
            title: occurrence.event.title,
            subtitle:
                '${mediumDateLabel(occurrence.start)} · ${formatEventTime(occurrence, use24Hour: widget.controller.use24Hour)}${_sourceSuffix(occurrence.event)}',
            onTap: () =>
                Navigator.of(context)
                    .pop(_SearchSelection.event(occurrence.event)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Text(
            'Tip: search by title, place, note or calendar. No match? Turn your words into a new event.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
              color: colors.textTertiary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResults(
    BuildContext context,
    String query,
    List<SearchHit> hits,
  ) {
    final colors = context.colors;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      children: [
        if (hits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No events found',
              message:
                  'Nothing matches “$query”. Try another word,\nor turn it into a brand-new event below.',
              compact: true,
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            child: Text(
              '${hits.length} MATCH${hits.length == 1 ? '' : 'ES'}',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
                color: colors.textTertiary,
              ),
            ),
          ),
          for (final hit in hits)
            _SearchRow(
              accent: widget.controller.colorForEvent(hit.event),
              icon: widget.controller.iconForEvent(hit.event),
              title: hit.event.title,
              subtitle:
                  '${mediumDateLabel(hit.occurrence.start)} · ${formatEventTime(hit.occurrence, use24Hour: widget.controller.use24Hour)} · ${widget.controller.categoryById(hit.event.categoryId).name}${_sourceSuffix(hit.event)}',
              onTap: () =>
                  Navigator.of(context).pop(_SearchSelection.event(hit.event)),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
          child: Divider(height: 1, color: colors.border),
        ),
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                Navigator.of(context).pop(_SearchSelection.create(query)),
            hoverColor: colors.primary.withValues(alpha: 0.05),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.primarySoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 20,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create “$query”',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'New event with this title',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.subdirectory_arrow_left_rounded,
                    size: 17,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = context.categoryForeground(accent);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: colors.primary.withValues(alpha: 0.05),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: context.isDark ? 0.22 : 0.13),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: fg),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.north_west_rounded,
                size: 15,
                color: colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surfaceMuted,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 16, color: colors.textSecondary),
          ),
        ),
      ),
    );
  }
}
