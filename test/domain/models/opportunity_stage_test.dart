import 'package:flutter_test/flutter_test.dart';
import 'package:pocketcrm/core/utils/color_utils.dart';
import 'package:pocketcrm/domain/models/metadata/field_metadata.dart';
import 'package:pocketcrm/domain/models/metadata/field_option.dart';
import 'package:pocketcrm/domain/models/opportunity_stage.dart';

/// `opportunity.stage` options from the report in issue #57, shuffled.
const _options = [
  {'value': 'SCREENING', 'label': 'Screening', 'position': 7, 'color': 'gray', 'isActive': false},
  {'value': 'MEETING', 'label': 'Meeting', 'position': 8, 'color': 'gray', 'isActive': false},
  {'value': 'PROPOSAL', 'label': 'Proposal', 'position': 9, 'color': 'gray', 'isActive': false},
  {'value': 'CUSTOMER', 'label': 'Customer', 'position': 10, 'color': 'gray', 'isActive': false},
  {'value': 'CLOSED_LOST', 'label': 'Closed lost', 'position': 6, 'color': 'red'},
  {'value': 'CLOSED_WON', 'label': 'Closed won', 'position': 5, 'color': 'green'},
  {'value': 'PROPOSAL_SENT', 'label': 'Proposal sent', 'position': 4, 'color': 'mint'},
  {'value': 'QUALIFIED_TO_BUY', 'label': 'Qualified to buy', 'position': 3, 'color': 'cyan'},
  {'value': 'MEETING_BOOKED', 'label': 'Meeting booked', 'position': 2, 'color': 'sky'},
  {'value': 'QUALIFIED_LEAD', 'label': 'Qualified lead', 'position': 1, 'color': 'purple'},
  {'value': 'NEW', 'label': 'New', 'position': 0, 'color': 'yellow'},
];

OpportunityStageCatalog _catalog(Object? options) =>
    OpportunityStageCatalog.fromOptions(FieldOption.listFromJson(options));

List<String> _values(List<OpportunityStage> stages) =>
    stages.map((s) => s.value).toList();

void main() {
  const activeValues = [
    'NEW',
    'QUALIFIED_LEAD',
    'MEETING_BOOKED',
    'QUALIFIED_TO_BUY',
    'PROPOSAL_SENT',
    'CLOSED_WON',
    'CLOSED_LOST',
  ];

  group('columns', () {
    test('lists active stages by position, even when empty', () {
      final columns = _catalog(_options).columns(['PROPOSAL_SENT']);
      expect(_values(columns), activeValues);
      expect(columns[1].label, 'Qualified lead');
      expect(columns[1].color, 'purple');
    });

    test('keeps a deactivated stage while deals still use it', () {
      final columns = _catalog(_options).columns(['MEETING']);
      expect(_values(columns), [...activeValues, 'MEETING']);
      expect(columns.last.isSelectable, isFalse);
    });

    test('appends stages missing from the metadata', () {
      final columns = _catalog(_options).columns(['LEGACY_STAGE']);
      expect(columns.last.label, 'Legacy Stage');
      expect(columns.last.isSelectable, isFalse);
    });
  });

  test('a renamed standard option uses its configured label', () {
    final catalog = _catalog([
      {'value': 'CUSTOMER', 'label': 'Proposal sent', 'position': 0, 'color': 'mint'},
    ]);
    expect(catalog.resolve('CUSTOMER').label, 'Proposal sent');
  });

  group('choices', () {
    test('never offer deactivated stages', () {
      final choices = _catalog(_options).choices(['MEETING'], current: 'NEW');
      expect(_values(choices), activeValues);
    });

    test('keep the current stage when it was deactivated', () {
      final choices = _catalog(_options).choices([], current: 'MEETING');
      expect(_values(choices), [...activeValues, 'MEETING']);
    });
  });

  group('defaultValue', () {
    test('is NEW when that stage is active', () {
      expect(_catalog(_options).defaultValue, 'NEW');
    });

    test('is the first active stage when NEW is missing or inactive', () {
      expect(
        _catalog([
          {'value': 'NEW', 'label': 'New', 'position': 0, 'isActive': false},
          {'value': 'WARM', 'label': 'Warm', 'position': 2},
          {'value': 'LEAD', 'label': 'Lead', 'position': 1},
        ]).defaultValue,
        'LEAD',
      );
    });
  });

  test('falls back to the default stages without metadata', () {
    for (final options in [null, const [], 'unexpected']) {
      final catalog = _catalog(options);
      expect(_values(catalog.columns(['CLOSED_WON'])), [
        'NEW',
        'SCREENING',
        'MEETING',
        'PROPOSAL',
        'CUSTOMER',
        'CLOSED_WON',
      ]);
      expect(_values(catalog.choices(['CLOSED_WON'])), contains('CLOSED_WON'));
      expect(catalog.defaultValue, 'NEW');
    }
  });

  test('malformed options are skipped without failing', () {
    final options = FieldOption.listFromJson([
      'x',
      null,
      {'label': 'No value'},
      {'value': 'OK', 'position': 1.0},
    ]);
    expect(options.map((o) => o.value), ['OK']);
    expect(_catalog([{'value': 'OK_THEN'}]).resolve('OK_THEN').label, 'Ok Then');
  });

  test('FieldMetadata reads options and tolerates their absence', () {
    final json = {'id': '1', 'name': 'stage', 'type': 'SELECT'};
    expect(FieldMetadata.fromJson(json).options, isEmpty);
    expect(FieldMetadata.fromJson({...json, 'options': null}).options, isEmpty);

    final field = FieldMetadata.fromJson({...json, 'options': _options});
    expect(field.options, hasLength(_options.length));
    expect(FieldMetadata.fromJson(field.toJson()), field);
  });

  test('every Twenty tag color is mapped', () {
    // TAG_COLORS in twenty-shared.
    const names = [
      'red', 'ruby', 'crimson', 'tomato', 'orange', 'amber', 'yellow', 'lime',
      'grass', 'green', 'jade', 'mint', 'turquoise', 'cyan', 'sky', 'blue',
      'iris', 'violet', 'purple', 'plum', 'pink', 'bronze', 'gold', 'brown',
      'gray',
    ];
    final colors = names.map(ColorUtils.tagColor).toList();
    expect(colors, everyElement(isNotNull));
    expect(colors.toSet(), hasLength(names.length));
    expect(ColorUtils.tagColor(null), isNull);
    expect(ColorUtils.tagColor('unknown'), isNull);
  });
}
