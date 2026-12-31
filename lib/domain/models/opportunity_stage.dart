import 'package:pocketcrm/domain/models/metadata/field_option.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';

/// A pipeline stage ready to be displayed.
class OpportunityStage {
  final String value;
  final String label;

  /// Twenty tag color name, null when the stage is not described by metadata.
  final String? color;

  /// Whether a deal can be created in, or moved to, this stage.
  final bool isSelectable;

  const OpportunityStage({
    required this.value,
    required this.label,
    this.color,
    this.isSelectable = true,
  });

  @override
  bool operator ==(Object other) =>
      other is OpportunityStage &&
      other.value == value &&
      other.label == label &&
      other.color == color &&
      other.isSelectable == isSelectable;

  @override
  int get hashCode => Object.hash(value, label, color, isSelectable);
}

/// The stages configured in the workspace, in pipeline order.
///
/// Built from the options of the `opportunity.stage` field. When they are not
/// available, it falls back to Twenty's default stages.
class OpportunityStageCatalog {
  final Map<String, OpportunityStage> _stages;
  final bool _fromMetadata;

  const OpportunityStageCatalog._(this._stages, this._fromMetadata);

  factory OpportunityStageCatalog.fromOptions(List<FieldOption> options) {
    if (!options.any((o) => o.isActive)) {
      return OpportunityStageCatalog.fallback();
    }

    // List.sort is not stable, so equal positions keep the server order
    // through the index.
    final indexed = options.indexed.toList()
      ..sort((a, b) {
        final byPosition = a.$2.position.compareTo(b.$2.position);
        return byPosition != 0 ? byPosition : a.$1.compareTo(b.$1);
      });

    final stages = <String, OpportunityStage>{};
    for (final (_, o) in indexed) {
      stages.putIfAbsent(
        o.value,
        () => OpportunityStage(
          value: o.value,
          label: o.label.isNotEmpty
              ? o.label
              : Opportunity.formatStageLabel(o.value),
          color: o.color,
          isSelectable: o.isActive,
        ),
      );
    }
    return OpportunityStageCatalog._(stages, true);
  }

  factory OpportunityStageCatalog.fallback() => OpportunityStageCatalog._({
    for (final value in Opportunity.defaultStages)
      value: OpportunityStage(
        value: value,
        label: Opportunity.formatStageLabel(value),
      ),
  }, false);

  /// The stage for a raw [value], including deactivated and unknown ones.
  OpportunityStage resolve(String value) =>
      _stages[value] ??
      OpportunityStage(
        value: value,
        label: Opportunity.formatStageLabel(value),
        // Without metadata we cannot tell whether the stage is still valid.
        isSelectable: !_fromMetadata,
      );

  /// Pipeline columns: every active stage, even when empty, plus the
  /// deactivated or unknown ones that still hold deals.
  List<OpportunityStage> columns(Iterable<String> usedValues) {
    final used = usedValues.where((v) => v.isNotEmpty).toSet();
    return [
      ..._stages.values.where((s) => s.isSelectable || used.contains(s.value)),
      ...used.where((v) => !_stages.containsKey(v)).map(resolve),
    ];
  }

  /// Stages a deal can be assigned to. [current] is kept in the list even when
  /// it is no longer selectable, so the current choice stays visible.
  List<OpportunityStage> choices(
    Iterable<String> usedValues, {
    String? current,
  }) => columns([
    ...usedValues,
    ?current,
  ]).where((s) => s.isSelectable || s.value == current).toList();

  /// Stage for new deals: `NEW` when available, else the first active one.
  String get defaultValue {
    final fallback = _stages['NEW'];
    if (fallback != null && fallback.isSelectable) return fallback.value;
    return _stages.values.where((s) => s.isSelectable).firstOrNull?.value ??
        'NEW';
  }
}
