import 'package:material_ui/material_ui.dart';

/// External services CalendarCraft can link to. A single provider can be
/// connected more than once (for example a work and a personal Google account).
enum CalendarProvider { google, outlook, apple, ics }

extension CalendarProviderX on CalendarProvider {
  String get label {
    switch (this) {
      case CalendarProvider.google:
        return 'Google Calendar';
      case CalendarProvider.outlook:
        return 'Microsoft Outlook';
      case CalendarProvider.apple:
        return 'Apple iCloud';
      case CalendarProvider.ics:
        return 'ICS / Webcal feed';
    }
  }

  String get shortLabel {
    switch (this) {
      case CalendarProvider.google:
        return 'Google';
      case CalendarProvider.outlook:
        return 'Outlook';
      case CalendarProvider.apple:
        return 'iCloud';
      case CalendarProvider.ics:
        return 'ICS feed';
    }
  }

  String get description {
    switch (this) {
      case CalendarProvider.google:
        return 'Gmail and Google Workspace calendars';
      case CalendarProvider.outlook:
        return 'Outlook.com and Microsoft 365';
      case CalendarProvider.apple:
        return 'iCloud calendars on Apple devices';
      case CalendarProvider.ics:
        return 'Any public .ics or webcal address';
    }
  }

  IconData get icon {
    switch (this) {
      case CalendarProvider.google:
        return Icons.calendar_month_rounded;
      case CalendarProvider.outlook:
        return Icons.mail_outline_rounded;
      case CalendarProvider.apple:
        return Icons.cloud_outlined;
      case CalendarProvider.ics:
        return Icons.rss_feed_rounded;
    }
  }

  int get defaultColorValue {
    switch (this) {
      case CalendarProvider.google:
        return 0xFF4285F4;
      case CalendarProvider.outlook:
        return 0xFF0F6CBD;
      case CalendarProvider.apple:
        return 0xFF8E8E93;
      case CalendarProvider.ics:
        return 0xFFEF6C35;
    }
  }

  bool get isFeed => this == CalendarProvider.ics;

  String get defaultCalendarName => label;

  String get accountLabel => isFeed ? 'Feed URL' : 'Account email';

  String get accountHint {
    switch (this) {
      case CalendarProvider.google:
        return 'you@gmail.com';
      case CalendarProvider.outlook:
        return 'you@outlook.com';
      case CalendarProvider.apple:
        return 'you@icloud.com';
      case CalendarProvider.ics:
        return 'https://example.com/team.ics';
    }
  }

  static CalendarProvider fromKey(String? key) {
    return CalendarProvider.values.firstWhere(
      (value) => value.name == key,
      orElse: () => CalendarProvider.google,
    );
  }
}

/// A calendar account or feed linked to the workspace. Events imported from a
/// connection carry its [id] in `CalendarEvent.connectionId`.
class CalendarConnection {
  const CalendarConnection({
    required this.id,
    required this.provider,
    required this.name,
    required this.account,
    required this.colorValue,
    required this.connectedAt,
    required this.lastSyncedAt,
    this.enabled = true,
  });

  final String id;
  final CalendarProvider provider;

  /// User-facing label so multiple accounts can be told apart.
  final String name;

  /// Email address for account providers, or the feed URL for ICS feeds.
  final String account;
  final int colorValue;
  final DateTime connectedAt;
  final DateTime lastSyncedAt;

  /// When false the connection's events are hidden from every calendar view.
  final bool enabled;

  Color get color => Color(colorValue);
  bool get isFeed => provider.isFeed;

  CalendarConnection copyWith({
    String? id,
    CalendarProvider? provider,
    String? name,
    String? account,
    int? colorValue,
    DateTime? connectedAt,
    DateTime? lastSyncedAt,
    bool? enabled,
  }) {
    return CalendarConnection(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      name: name ?? this.name,
      account: account ?? this.account,
      colorValue: colorValue ?? this.colorValue,
      connectedAt: connectedAt ?? this.connectedAt,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'provider': provider.name,
    'name': name,
    'account': account,
    'colorValue': colorValue,
    'connectedAt': connectedAt.toIso8601String(),
    'lastSyncedAt': lastSyncedAt.toIso8601String(),
    'enabled': enabled,
  };

  factory CalendarConnection.fromJson(Map<String, dynamic> json) {
    final provider = CalendarProviderX.fromKey(json['provider'] as String?);
    final now = DateTime.now();
    return CalendarConnection(
      id: json['id'] as String? ?? 'connection_unknown',
      provider: provider,
      name: json['name'] as String? ?? provider.defaultCalendarName,
      account: json['account'] as String? ?? '',
      colorValue: json['colorValue'] as int? ?? provider.defaultColorValue,
      connectedAt:
          DateTime.tryParse(json['connectedAt'] as String? ?? '') ?? now,
      lastSyncedAt:
          DateTime.tryParse(json['lastSyncedAt'] as String? ?? '') ?? now,
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}
