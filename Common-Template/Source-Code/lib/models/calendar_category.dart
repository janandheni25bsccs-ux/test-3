import 'package:material_ui/material_ui.dart';

/// A colour-coded calendar that groups related events.
class CalendarCategory {
  const CalendarCategory({
    required this.id,
    required this.name,
    required this.colorValue,
  });

  final String id;
  final String name;
  final int colorValue;

  Color get color => Color(colorValue);

  IconData get icon {
    switch (id) {
      case 'work':
        return Icons.work_outline_rounded;
      case 'personal':
        return Icons.wb_sunny_outlined;
      case 'health':
        return Icons.favorite_outline_rounded;
      case 'social':
        return Icons.people_outline_rounded;
      case 'focus':
        return Icons.center_focus_strong_outlined;
      default:
        return Icons.sell_outlined;
    }
  }

  CalendarCategory copyWith({String? id, String? name, int? colorValue}) {
    return CalendarCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
  };

  factory CalendarCategory.fromJson(Map<String, dynamic> json) {
    return CalendarCategory(
      id: json['id'] as String,
      name: json['name'] as String,
      colorValue: json['colorValue'] as int,
    );
  }

  static const List<int> presetColors = [
    0xFF5B5BD6, // indigo
    0xFFF26B5B, // coral
    0xFF14A38B, // teal
    0xFFE29A0F, // amber
    0xFFA855F7, // violet
    0xFFE0508C, // rose
    0xFF3B82F6, // blue
    0xFF22A06B, // green
    0xFFEF6C35, // orange
    0xFF64748B, // slate
  ];

  static const List<CalendarCategory> defaults = [
    CalendarCategory(id: 'work', name: 'Work', colorValue: 0xFF5B5BD6),
    CalendarCategory(id: 'personal', name: 'Personal', colorValue: 0xFFF26B5B),
    CalendarCategory(id: 'focus', name: 'Focus', colorValue: 0xFFA855F7),
    CalendarCategory(id: 'health', name: 'Health', colorValue: 0xFF14A38B),
    CalendarCategory(id: 'social', name: 'Social', colorValue: 0xFFE29A0F),
  ];
}
