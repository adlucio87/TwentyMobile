// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';
import 'field_option.dart';

part 'field_metadata.freezed.dart';
part 'field_metadata.g.dart';

@freezed
class FieldMetadata with _$FieldMetadata {
  factory FieldMetadata({
    required String id,
    required String name,
    required String type,
    String? label,
    @Default(true) bool isActive,
    @Default(false) bool isCustom,
    @JsonKey(fromJson: FieldOption.listFromJson, toJson: FieldOption.listToJson)
    @Default([])
    List<FieldOption> options,
  }) = _FieldMetadata;

  factory FieldMetadata.fromJson(Map<String, dynamic> json) =>
      _$FieldMetadataFromJson(json);
}
