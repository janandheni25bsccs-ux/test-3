import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/calendar_category.dart';
import '../models/calendar_connection.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';

/// A colour-tinted provider mark used in connection lists and pickers.
class ConnectionBadge extends StatelessWidget {
  const ConnectionBadge({
    super.key,
    required this.provider,
    required this.colorValue,
    this.size = 38,
  });

  final CalendarProvider provider;
  final int colorValue;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Color(colorValue);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: context.isDark ? 0.26 : 0.14),
          context.colors.surface,
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(
          color: color.withValues(alpha: context.isDark ? 0.36 : 0.20),
        ),
      ),
      child: Icon(
        provider.icon,
        size: size * 0.5,
        color: context.categoryForeground(color),
      ),
    );
  }
}

String connectionStatusLabel({
  required CalendarConnection connection,
  required DateTime now,
  required int eventCount,
}) {
  final countLabel = '$eventCount event${eventCount == 1 ? '' : 's'}';
  if (!connection.enabled) return 'Hidden · $countLabel';
  final diff = now.difference(connection.lastSyncedAt);
  if (diff.isNegative || diff.inSeconds < 45) {
    return '$countLabel · Synced just now';
  }
  if (diff.inMinutes < 60) {
    return '$countLabel · Synced ${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return '$countLabel · Synced ${diff.inHours}h ago';
  }
  return '$countLabel · Synced ${diff.inDays}d ago';
}

/// Opens the provider picker + account form for connecting a calendar.
Future<CalendarConnection?> showConnectCalendarDialog(
  BuildContext context,
) async {
  return showDialog<CalendarConnection>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.46),
    builder: (_) => const ConnectCalendarDialog(),
  );
}

class ConnectCalendarDialog extends StatefulWidget {
  const ConnectCalendarDialog({super.key});

  @override
  State<ConnectCalendarDialog> createState() => _ConnectCalendarDialogState();
}

class _ConnectCalendarDialogState extends State<ConnectCalendarDialog> {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _feedPattern = RegExp(
    r'^(https?|webcal)://[^\s]+$',
    caseSensitive: false,
  );

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _accountController = TextEditingController();

  CalendarProvider _provider = CalendarProvider.google;
  int _colorValue = CalendarProvider.google.defaultColorValue;
  bool _nameEdited = false;
  bool _colorEdited = false;
  String? _nameError;
  String? _accountError;

  static final List<int> _palette = <int>{
    ...CalendarCategory.presetColors,
    ...CalendarProvider.values.map((provider) => provider.defaultColorValue),
  }.toList(growable: false);

  @override
  void initState() {
    super.initState();
    _nameController.text = _provider.defaultCalendarName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _accountController.dispose();
    super.dispose();
  }

  void _selectProvider(CalendarProvider provider) {
    if (provider == _provider) return;
    setState(() {
      _provider = provider;
      if (!_nameEdited) {
        _nameController.text = provider.defaultCalendarName;
      }
      if (!_colorEdited) {
        _colorValue = provider.defaultColorValue;
      }
      _nameError = null;
      _accountError = null;
    });
  }

  void _submit() {
    final provider = _provider;
    final name = _nameController.text.trim();
    final account = _accountController.text.trim();
    final controller = context.read<CalendarController>();

    String? nameError;
    String? accountError;
    if (name.isEmpty) {
      nameError = 'Give this calendar a name.';
    }
    if (account.isEmpty) {
      accountError = provider.isFeed
          ? 'Paste the feed URL to connect.'
          : 'Enter the email for this account.';
    } else if (provider.isFeed) {
      if (!_feedPattern.hasMatch(account)) {
        accountError = 'Use a full http(s) or webcal address.';
      }
    } else if (!_emailPattern.hasMatch(account)) {
      accountError = 'Enter a valid email address.';
    }

    if (nameError == null &&
        accountError == null &&
        controller.isConnectionAccountTaken(provider, account)) {
      accountError = 'This account is already connected.';
    }

    if (nameError != null || accountError != null) {
      setState(() {
        _nameError = nameError;
        _accountError = accountError;
      });
      return;
    }

    final connection = controller.connectCalendar(
      provider: provider,
      name: name,
      account: account,
      colorValue: _colorValue,
    );
    if (connection == null) {
      setState(() => _accountError = 'Could not connect this calendar.');
      return;
    }
    Navigator.of(context).pop(connection);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final media = MediaQuery.of(context);
    final isPhone = media.size.width < 640;
    final horizontal = isPhone ? 18.0 : 22.0;
    final maxHeight = media.size.height - (isPhone ? 36 : 64);

    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.all(isPhone ? 14 : 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 540, maxHeight: maxHeight),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              isPhone ? 18 : 20,
              horizontal,
              18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: colors.primarySoft,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.add_link_rounded,
                        size: 21,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Connect a calendar',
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
                            'Bring another schedule into one calm view',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _DialogCloseButton(
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primarySoft.withValues(
                      alpha: context.isDark ? 0.55 : 0.7,
                    ),
                    borderRadius: BorderRadius.circular(13),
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
                          Icons.cloud_off_outlined,
                          size: 16,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your connection stays on this device. This local preview adds a sample schedule you can edit, hide or remove anytime.',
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
                const SizedBox(height: 16),
                _FieldLabel('Provider'),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 8.0;
                    final itemWidth = (constraints.maxWidth - gap) / 2;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final provider in CalendarProvider.values)
                          SizedBox(
                            width: itemWidth,
                            child: _ProviderTile(
                              key: Key('connect-provider-${provider.name}'),
                              provider: provider,
                              selected: provider == _provider,
                              onTap: () => _selectProvider(provider),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                _FieldLabel('Calendar name'),
                const SizedBox(height: 7),
                TextField(
                  key: const Key('connect-calendar-name'),
                  controller: _nameController,
                  maxLength: 28,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    _nameEdited = true;
                    if (_nameError != null) {
                      setState(() => _nameError = null);
                    }
                  },
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'e.g. Work calendar',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.label_outline_rounded,
                      size: 18,
                    ),
                    errorText: _nameError,
                  ),
                ),
                const SizedBox(height: 12),
                _FieldLabel(_provider.accountLabel),
                const SizedBox(height: 7),
                TextField(
                  key: const Key('connect-calendar-account'),
                  controller: _accountController,
                  keyboardType: _provider.isFeed
                      ? TextInputType.url
                      : TextInputType.emailAddress,
                  autocorrect: !_provider.isFeed,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) {
                    if (_accountError != null) {
                      setState(() => _accountError = null);
                    }
                  },
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: _provider.accountHint,
                    prefixIcon: Icon(
                      _provider.isFeed
                          ? Icons.link_rounded
                          : Icons.alternate_email_rounded,
                      size: 18,
                    ),
                    errorText: _accountError,
                  ),
                ),
                const SizedBox(height: 14),
                _FieldLabel('Color'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final value in _palette)
                      _ConnectionColorDot(
                        value: value,
                        selected: value == _colorValue,
                        onTap: () {
                          _colorEdited = true;
                          setState(() => _colorValue = value);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Spacer(),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                      ),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      key: const Key('connect-calendar-submit'),
                      onPressed: _submit,
                      icon: const Icon(Icons.link_rounded, size: 17),
                      label: const Text('Connect calendar'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirms disconnecting [connection] and removes its imported events.
Future<bool> confirmDisconnectCalendar(
  BuildContext context,
  CalendarConnection connection,
) async {
  final colors = context.colors;
  final controller = context.read<CalendarController>();
  final count = controller.eventCountForConnection(connection.id);
  final confirmed = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.surface,
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      title: Text(
        'Disconnect “${connection.name}”?',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
      content: Text(
        count == 0
            ? 'This calendar will be removed from CalendarCraft. Your events on ${connection.provider.label} are not changed.'
            : '$count event${count == 1 ? '' : 's'} from this calendar will be removed from CalendarCraft. Your events on ${connection.provider.label} are not changed.',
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
          key: const Key('disconnect-calendar-confirm'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: colors.danger,
            foregroundColor: Colors.white,
            minimumSize: const Size(0, 40),
          ),
          child: const Text('Disconnect'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  controller.disconnectCalendar(connection.id);
  return true;
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    super.key,
    required this.provider,
    required this.selected,
    required this.onTap,
  });

  final CalendarProvider provider;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final providerColor = Color(provider.defaultColorValue);
    final radius = BorderRadius.circular(14);
    return Material(
      color: selected
          ? Color.alphaBlend(
              providerColor.withValues(alpha: context.isDark ? 0.22 : 0.10),
              colors.surface,
            )
          : colors.surfaceMuted.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected
              ? providerColor.withValues(alpha: context.isDark ? 0.75 : 0.65)
              : colors.border,
          width: selected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 58),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ConnectionBadge(
                  provider: provider,
                  colorValue: provider.defaultColorValue,
                  size: 34,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    provider.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.05,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                  size: 17,
                  color: selected ? providerColor : colors.borderStrong,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ConnectionColorDot extends StatelessWidget {
  const _ConnectionColorDot({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tooltip(
      message: 'Choose colour',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 32,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? colors.textPrimary : Colors.transparent,
              width: 1.7,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Color(value),
              shape: BoxShape.circle,
            ),
            child: selected
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : null,
          ),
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
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        color: context.colors.textTertiary,
        height: 1.2,
      ),
    );
  }
}

class _DialogCloseButton extends StatelessWidget {
  const _DialogCloseButton({required this.onTap});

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
