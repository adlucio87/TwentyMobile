/// One choice of a SELECT / MULTI_SELECT field, as configured in Twenty.
class FieldOption {
  final String value;
  final String label;
  final int position;

  /// Twenty tag color name (e.g. `purple`), null when the server sent none.
  final String? color;

  /// Twenty only sends `isActive` when it is false: a deactivated option stays
  /// on the records that use it but can no longer be picked.
  final bool isActive;

  const FieldOption({
    required this.value,
    required this.label,
    this.position = 0,
    this.color,
    this.isActive = true,
  });

  /// Parses the `options` of a field. Malformed entries are skipped, so one
  /// unexpected option can never make the whole workspace metadata unreadable.
  static List<FieldOption> listFromJson(Object? json) {
    if (json is! List) return const [];
    final options = <FieldOption>[];
    for (final raw in json) {
      if (raw is! Map) continue;
      final value = raw['value'];
      if (value is! String || value.isEmpty) continue;
      final label = raw['label'];
      final position = raw['position'];
      final color = raw['color'];
      options.add(
        FieldOption(
          value: value,
          label: label is String ? label.trim() : '',
          position: position is num ? position.toInt() : options.length,
          color: color is String ? color : null,
          isActive: raw['isActive'] != false,
        ),
      );
    }
    return options;
  }

  static List<Map<String, dynamic>> listToJson(List<FieldOption> options) => [
    for (final o in options)
      {
        'value': o.value,
        'label': o.label,
        'position': o.position,
        'color': o.color,
        'isActive': o.isActive,
      },
  ];

  @override
  bool operator ==(Object other) =>
      other is FieldOption &&
      other.value == value &&
      other.label == label &&
      other.position == position &&
      other.color == color &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(value, label, position, color, isActive);
}
