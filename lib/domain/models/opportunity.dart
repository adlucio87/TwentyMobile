import 'package:intl/intl.dart';

class Opportunity {
  final String id;
  final String name;
  final int? amountMicros;
  final String currencyCode;
  final String stage;
  final DateTime? closeDate;
  final String? companyId;
  final String? companyName;
  final String? pointOfContactId;
  final String? pointOfContactName;
  final DateTime? createdAt;
  final Map<String, dynamic> customFields;

  const Opportunity({
    required this.id,
    required this.name,
    this.amountMicros,
    this.currencyCode = 'EUR',
    this.stage = 'NEW',
    this.closeDate,
    this.companyId,
    this.companyName,
    this.pointOfContactId,
    this.pointOfContactName,
    this.createdAt,
    this.customFields = const {},
  });

  static const List<String> defaultStages = [
    'NEW',
    'SCREENING',
    'MEETING',
    'PROPOSAL',
    'CUSTOMER',
  ];

  double? get amountValue =>
      amountMicros != null ? amountMicros! / 1000000.0 : null;

  String get formattedAmount {
    final val = amountValue;
    if (val == null) return '—';
    final symbol = switch (currencyCode.toUpperCase()) {
      'EUR' => '€',
      'USD' => '\$',
      'GBP' => '£',
      'CHF' => 'CHF ',
      _ => '$currencyCode ',
    };
    final fmt = NumberFormat.decimalPattern();
    if (val == val.roundToDouble()) {
      return '$symbol${fmt.format(val.round())}';
    }
    return '$symbol${val.toStringAsFixed(2)}';
  }

  static String formatStageLabel(String rawStage) {
    if (rawStage.trim().isEmpty) return 'New';
    return rawStage
        .split('_')
        .where((p) => p.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  String get stageLabel => formatStageLabel(stage);

  Opportunity copyWith({
    String? id,
    String? name,
    int? amountMicros,
    bool clearAmount = false,
    String? currencyCode,
    String? stage,
    DateTime? closeDate,
    bool clearCloseDate = false,
    String? companyId,
    bool clearCompany = false,
    String? companyName,
    String? pointOfContactId,
    bool clearPointOfContact = false,
    String? pointOfContactName,
    DateTime? createdAt,
    Map<String, dynamic>? customFields,
  }) {
    return Opportunity(
      id: id ?? this.id,
      name: name ?? this.name,
      amountMicros: clearAmount ? null : (amountMicros ?? this.amountMicros),
      currencyCode: currencyCode ?? this.currencyCode,
      stage: stage ?? this.stage,
      closeDate: clearCloseDate ? null : (closeDate ?? this.closeDate),
      companyId: clearCompany ? null : (companyId ?? this.companyId),
      companyName: clearCompany ? null : (companyName ?? this.companyName),
      pointOfContactId: clearPointOfContact
          ? null
          : (pointOfContactId ?? this.pointOfContactId),
      pointOfContactName: clearPointOfContact
          ? null
          : (pointOfContactName ?? this.pointOfContactName),
      createdAt: createdAt ?? this.createdAt,
      customFields: customFields ?? this.customFields,
    );
  }

  factory Opportunity.fromTwenty(Map<String, dynamic> json) {
    int? amountMicros;
    String currencyCode = 'EUR';
    final amountObj = json['amount'];
    if (amountObj is Map) {
      final rawMicros = amountObj['amountMicros'];
      if (rawMicros is int) {
        amountMicros = rawMicros;
      } else if (rawMicros is num) {
        amountMicros = rawMicros.toInt();
      } else if (rawMicros is String && rawMicros.isNotEmpty) {
        amountMicros = int.tryParse(rawMicros);
      }
      final rawCurr = amountObj['currencyCode'];
      if (rawCurr is String && rawCurr.isNotEmpty) {
        currencyCode = rawCurr;
      }
    }

    String? companyId = json['companyId'] as String?;
    String? companyName;
    final companyObj = json['company'];
    if (companyObj is Map) {
      companyId ??= companyObj['id'] as String?;
      final rawCompanyName = companyObj['name'];
      companyName = rawCompanyName is Map
          ? rawCompanyName['text'] as String?
          : rawCompanyName as String?;
    }

    String? pocId = json['pointOfContactId'] as String?;
    String? pocName;
    final pocObj = json['pointOfContact'];
    if (pocObj is Map) {
      pocId ??= pocObj['id'] as String?;
      final nameMap = pocObj['name'];
      if (nameMap is Map) {
        final first = nameMap['firstName'] ?? '';
        final last = nameMap['lastName'] ?? '';
        final combined = '$first $last'.trim();
        if (combined.isNotEmpty) pocName = combined;
      }
    }

    DateTime? parseDate(dynamic raw) {
      if (raw is String && raw.isNotEmpty) {
        return DateTime.tryParse(raw);
      }
      return null;
    }

    const knownKeys = {
      'id', 'name', 'amount', 'stage', 'closeDate', 'company', 'companyId',
      'pointOfContact', 'pointOfContactId', 'createdAt', 'updatedAt',
      '__typename', 'searchVector', 'position',
    };

    final customFields = <String, dynamic>{};
    json.forEach((key, value) {
      if (!knownKeys.contains(key)) {
        customFields[key] = value;
      }
    });

    return Opportunity(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      amountMicros: amountMicros,
      currencyCode: currencyCode,
      stage: (json['stage'] as String?)?.isNotEmpty == true
          ? json['stage'] as String
          : 'NEW',
      closeDate: parseDate(json['closeDate']),
      companyId: companyId,
      companyName: companyName,
      pointOfContactId: pocId,
      pointOfContactName: pocName,
      createdAt: parseDate(json['createdAt']),
      customFields: customFields,
    );
  }
}
