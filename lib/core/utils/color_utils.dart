import 'package:flutter/material.dart';

class ColorUtils {
  /// Generates a consistent Twenty-style harmonious accent color for a given string.
  static Color avatarColor(String name) {
    if (name.isEmpty) return const Color(0xFF71717A);
    const colors = [
      Color(0xFF3B82F6), // Sapphire blue
      Color(0xFF8B5CF6), // Violet
      Color(0xFF10B981), // Emerald
      Color(0xFFF59E0B), // Amber
      Color(0xFFEC4899), // Pink
      Color(0xFF06B6D4), // Cyan
      Color(0xFFF97316), // Orange
      Color(0xFF6366F1), // Indigo
    ];
    final index = name.codeUnits.fold<int>(0, (a, b) => a + b) % colors.length;
    return colors[index];
  }

  /// Semantic color for opportunity/pipeline stages or status tags.
  static Color stageColor(String stage) {
    final s = stage.toUpperCase();
    if (s.contains('WON') || s.contains('CLOSED_WON') || s.contains('CUSTOMER') || s.contains('DONE')) {
      return const Color(0xFF10B981); // Emerald
    }
    if (s.contains('LOST') || s.contains('CANCEL') || s.contains('CHURN')) {
      return const Color(0xFFEF4444); // Red
    }
    if (s.contains('PROPOSAL') || s.contains('NEGOTIATION') || s.contains('CONTRACT')) {
      return const Color(0xFF8B5CF6); // Violet
    }
    if (s.contains('MEETING') || s.contains('DEMO') || s.contains('SCREENING')) {
      return const Color(0xFFF59E0B); // Amber
    }
    if (s.contains('NEW') || s.contains('QUALIF') || s.contains('INCOMING')) {
      return const Color(0xFF3B82F6); // Blue
    }
    return avatarColor(stage);
  }

  /// Twenty tag colors, in shades readable as text on light and dark surfaces.
  static const Map<String, Color> _tagColors = {
    'red': Color(0xFFEF4444),
    'ruby': Color(0xFFE11D48),
    'crimson': Color(0xFFDB2777),
    'tomato': Color(0xFFE5533D),
    'orange': Color(0xFFF97316),
    'amber': Color(0xFFF59E0B),
    'yellow': Color(0xFFCA9A04),
    'lime': Color(0xFF7CB518),
    'grass': Color(0xFF46A758),
    'green': Color(0xFF16A34A),
    'jade': Color(0xFF29A383),
    'mint': Color(0xFF14B8A6),
    'turquoise': Color(0xFF0D9488),
    'cyan': Color(0xFF06B6D4),
    'sky': Color(0xFF0EA5E9),
    'blue': Color(0xFF3B82F6),
    'iris': Color(0xFF6366F1),
    'violet': Color(0xFF7C5CF6),
    'purple': Color(0xFF9333EA),
    'plum': Color(0xFFAB4ABA),
    'pink': Color(0xFFEC4899),
    'bronze': Color(0xFFA18072),
    'gold': Color(0xFF978365),
    'brown': Color(0xFFAD7F58),
    'gray': Color(0xFF71717A),
  };

  /// Color of a Twenty tag, or null when [name] is missing or unknown.
  static Color? tagColor(String? name) => _tagColors[name?.toLowerCase()];

  /// Maps Twenty CRM metadata icon identifiers (e.g. "IconBuildingSkyscraper")
  /// to crisp Material icons.
  static IconData iconFromTwentyName(String? rawIcon, {bool outlined = false}) {
    final iconStr = rawIcon?.toLowerCase() ?? '';
    if (iconStr.contains('building')) {
      return outlined ? Icons.business_outlined : Icons.business;
    }
    if (iconStr.contains('user') || iconStr.contains('person')) {
      return outlined ? Icons.people_outline : Icons.people;
    }
    if (iconStr.contains('target') || iconStr.contains('opportunity')) {
      return outlined ? Icons.monetization_on_outlined : Icons.monetization_on;
    }
    if (iconStr.contains('briefcase') || iconStr.contains('suitcase')) {
      return outlined ? Icons.work_outline : Icons.work;
    }
    if (iconStr.contains('calendar')) {
      return outlined ? Icons.calendar_today_outlined : Icons.calendar_today;
    }
    if (iconStr.contains('mail') || iconStr.contains('email')) {
      return outlined ? Icons.email_outlined : Icons.email;
    }
    if (iconStr.contains('phone')) {
      return outlined ? Icons.phone_outlined : Icons.phone;
    }
    if (iconStr.contains('rocket')) {
      return outlined ? Icons.rocket_launch_outlined : Icons.rocket_launch;
    }
    if (iconStr.contains('star')) {
      return outlined ? Icons.star_border : Icons.star;
    }
    if (iconStr.contains('chart') || iconStr.contains('graph')) {
      return outlined ? Icons.bar_chart_outlined : Icons.bar_chart;
    }
    if (iconStr.contains('file') || iconStr.contains('document')) {
      return outlined ? Icons.description_outlined : Icons.description;
    }
    if (iconStr.contains('tag')) {
      return outlined ? Icons.label_outline : Icons.label;
    }
    if (iconStr.contains('money') || iconStr.contains('currency') || iconStr.contains('dollar')) {
      return outlined ? Icons.payments_outlined : Icons.payments;
    }
    if (iconStr.contains('car') || iconStr.contains('vehicle')) {
      return outlined ? Icons.directions_car_outlined : Icons.directions_car;
    }
    if (iconStr.contains('home') || iconStr.contains('house')) {
      return outlined ? Icons.home_outlined : Icons.home;
    }
    if (iconStr.contains('map') || iconStr.contains('location')) {
      return outlined ? Icons.location_on_outlined : Icons.location_on;
    }
    if (iconStr.contains('settings') || iconStr.contains('gear')) {
      return outlined ? Icons.settings_outlined : Icons.settings;
    }
    if (iconStr.contains('heart')) {
      return outlined ? Icons.favorite_border : Icons.favorite;
    }
    if (iconStr.contains('check') || iconStr.contains('task')) {
      return outlined ? Icons.task_alt_outlined : Icons.task_alt;
    }
    if (iconStr.contains('list')) {
      return Icons.format_list_bulleted;
    }
    if (iconStr.contains('link') || iconStr.contains('chain')) {
      return Icons.link;
    }
    if (iconStr.contains('note') || iconStr.contains('sticky')) {
      return outlined ? Icons.sticky_note_2_outlined : Icons.sticky_note_2;
    }
    if (iconStr.contains('puzzle')) {
      return outlined ? Icons.extension_outlined : Icons.extension;
    }
    if (iconStr.contains('ticket')) {
      return outlined ? Icons.confirmation_number_outlined : Icons.confirmation_number;
    }
    if (iconStr.contains('folder') || iconStr.contains('project')) {
      return outlined ? Icons.folder_outlined : Icons.folder;
    }
    return outlined ? Icons.dataset_outlined : Icons.dataset;
  }
}
