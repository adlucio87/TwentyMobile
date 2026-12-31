import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:pocketcrm/core/di/metadata_provider.dart';
import 'package:pocketcrm/core/di/opportunity_providers.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/metadata/field_metadata.dart';
import 'package:pocketcrm/domain/models/metadata/field_option.dart';
import 'package:pocketcrm/domain/models/metadata/object_metadata.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/presentation/opportunities/opportunities_screen.dart';

import '../core/di/providers_test.mocks.dart';
import '../helpers/localized_app.dart';

class _FakeMetadata extends WorkspaceMetadata {
  _FakeMetadata(this.options);
  final List<FieldOption> options;

  @override
  Future<List<ObjectMetadata>> build() async => [
        ObjectMetadata(
          id: 'o',
          nameSingular: 'opportunity',
          namePlural: 'opportunities',
          fields: [
            FieldMetadata(id: 'f', name: 'stage', type: 'SELECT', options: options),
          ],
        ),
      ];
}

Opportunity _deal(int i, String stage) =>
    Opportunity(id: 'd-$i', name: 'Deal $i', stage: stage);

void main() {
  group('Opportunity Model & OpportunitiesScreen Tests', () {
    late MockCRMRepository mockCRMRepository;

    setUp(() {
      mockCRMRepository = MockCRMRepository();
    });

    test('Opportunity.fromTwenty parses currency micros, stage, company and contact', () {
      final opp = Opportunity.fromTwenty({
        'id': 'opp-1',
        'name': 'Enterprise License',
        'amount': {'amountMicros': 25000000000, 'currencyCode': 'EUR'},
        'stage': 'PROPOSAL',
        'closeDate': '2026-12-31T00:00:00.000Z',
        'company': {'id': 'comp-1', 'name': 'Twenty Inc'},
        'pointOfContact': {
          'id': 'p-1',
          'name': {'firstName': 'Ada', 'lastName': 'Lovelace'},
        },
      });

      expect(opp.id, 'opp-1');
      expect(opp.name, 'Enterprise License');
      expect(opp.amountValue, 25000);
      expect(opp.formattedAmount, contains('€'));
      expect(opp.stageLabel, 'Proposal');
      expect(opp.companyName, 'Twenty Inc');
      expect(opp.pointOfContactName, 'Ada Lovelace');
    });

    testWidgets('Renders Pipeline view and switches to List view', (tester) async {
      final deals = [
        const Opportunity(
          id: 'o-1',
          name: 'Cloud Migration',
          amountMicros: 12000000000,
          currencyCode: 'EUR',
          stage: 'NEW',
          companyName: 'Acme Corp',
        ),
        const Opportunity(
          id: 'o-2',
          name: 'Annual Renewal',
          amountMicros: 8500000000,
          currencyCode: 'EUR',
          stage: 'PROPOSAL',
          companyName: 'Globex',
        ),
      ];

      when(mockCRMRepository.getOpportunities()).thenAnswer(
        (_) async => (
          opportunities: deals,
          endCursor: null,
          hasNextPage: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            crmRepositoryProvider.overrideWith(
              (ref) => Future.value(mockCRMRepository),
            ),
          ],
          child: localizedTestApp(home: const OpportunitiesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Pipeline stage selector and first stage deal are visible
      expect(find.text('New'), findsWidgets);
      expect(find.text('Cloud Migration'), findsOneWidget);

      // Switch to List view
      await tester.tap(find.byIcon(Icons.view_agenda_outlined));
      await tester.pumpAndSettle();

      // Both deals across different stages are visible in List view
      expect(find.text('Cloud Migration'), findsOneWidget);
      expect(find.text('Annual Renewal'), findsOneWidget);
    });

    group('with workspace stages', () {
      const options = [
        FieldOption(value: 'NEW', label: 'Inbox', position: 0, color: 'yellow'),
        FieldOption(value: 'BOOKED', label: 'Meeting booked', position: 1, color: 'sky'),
        FieldOption(value: 'CUSTOMER', label: 'Proposal sent', position: 2, color: 'mint'),
        FieldOption(value: 'SCREENING', label: 'Screening', position: 3, isActive: false),
        FieldOption(value: 'MEETING', label: 'Old meeting', position: 4, isActive: false),
      ];

      /// Serves [deals] in pages, using the offset as cursor.
      void servePages(List<Opportunity> deals, {int size = 50}) {
        when(
          mockCRMRepository.getOpportunities(
            search: anyNamed('search'),
            after: anyNamed('after'),
          ),
        ).thenAnswer((call) async {
          final start =
              int.parse(call.namedArguments[#after] as String? ?? '0');
          final end = (start + size).clamp(0, deals.length);
          return (
            opportunities: deals.sublist(start, end),
            endCursor: '$end',
            hasNextPage: end < deals.length,
          );
        });
      }

      ProviderContainer container() {
        final container = ProviderContainer(
          overrides: [
            crmRepositoryProvider.overrideWith((ref) async => mockCRMRepository),
            workspaceMetadataProvider.overrideWith(() => _FakeMetadata(options)),
            isDemoModeProvider.overrideWith((ref) async => false),
          ],
        );
        addTearDown(container.dispose);
        return container;
      }

      Future<ProviderContainer> pump(WidgetTester tester) async {
        tester.view.physicalSize = const Size(2000, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final c = container();
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: localizedTestApp(home: const OpportunitiesScreen()),
          ),
        );
        await tester.pumpAndSettle();
        return c;
      }

      testWidgets('shows labels, empty stages and used inactive stages', (tester) async {
        servePages([_deal(1, 'NEW'), _deal(2, 'MEETING')]);
        await pump(tester);

        expect(find.text('Inbox'), findsWidgets);
        expect(find.text('Meeting booked'), findsWidgets);
        expect(find.text('Proposal sent'), findsWidgets);
        expect(find.text('Old meeting'), findsWidgets);
        expect(find.text('Customer'), findsNothing);
        expect(find.text('Screening'), findsNothing);
      });

      testWidgets('the picker offers active stages only', (tester) async {
        servePages([_deal(1, 'NEW'), _deal(2, 'MEETING')]);
        await pump(tester);
        await tester.tap(find.byIcon(Icons.swap_horiz_rounded).first);
        await tester.pumpAndSettle();

        Finder tile(String label) => find.widgetWithText(ListTile, label);
        expect(tile('Inbox'), findsOneWidget);
        expect(tile('Meeting booked'), findsOneWidget);
        expect(tile('Proposal sent'), findsOneWidget);
        expect(tile('Old meeting'), findsNothing);
      });

      testWidgets('counts cover the deals of every page', (tester) async {
        servePages([for (var i = 0; i < 120; i++) _deal(i, 'NEW')]);
        final c = await pump(tester);
        expect(c.read(opportunitiesProvider).value, hasLength(120));
        expect(find.text('120'), findsWidgets);
        expect(find.textContaining('+'), findsNothing);
      });

      testWidgets('keeps the selected stage when a column appears before it', (tester) async {
        servePages([_deal(1, 'NEW'), _deal(2, 'MEETING')]);
        final c = await pump(tester);
        await tester.ensureVisible(find.text('Old meeting').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Old meeting').first);
        await tester.pumpAndSettle();
        expect(find.text('Deal 2'), findsOneWidget);

        final notifier = c.read(opportunitiesProvider.notifier);
        notifier.state = AsyncValue.data([
          ...c.read(opportunitiesProvider).value!,
          _deal(3, 'SCREENING'),
        ]);
        await tester.pumpAndSettle();
        final pages = tester.widget<PageView>(find.byType(PageView));
        expect(pages.controller!.page, 4);
      });

      test('loadAll stops at the limit and stays marked as partial', () async {
        servePages(
          [for (var i = 0; i < 1500; i++) _deal(i, 'NEW')],
          size: 200,
        );
        final c = container();
        await c.read(opportunitiesProvider.future);
        final notifier = c.read(opportunitiesProvider.notifier);
        await notifier.loadAll();
        expect(
          c.read(opportunitiesProvider).value,
          hasLength(OpportunitiesNotifier.maxPipelineDeals),
        );
        expect(notifier.hasNextPage, isTrue);
      });

      test('a failed page keeps the deals already loaded', () async {
        when(mockCRMRepository.getOpportunities()).thenAnswer(
          (_) async => (
            opportunities: [_deal(1, 'NEW')],
            endCursor: 'c',
            hasNextPage: true,
          ),
        );
        when(mockCRMRepository.getOpportunities(after: 'c'))
            .thenThrow(Exception('offline'));
        final c = container();
        await c.read(opportunitiesProvider.future);
        final notifier = c.read(opportunitiesProvider.notifier);
        await notifier.loadAll();
        expect(c.read(opportunitiesProvider).value, hasLength(1));
        expect(notifier.hasNextPage, isTrue);
      });

      test('a page of the previous list is dropped after a search', () async {
        final slowPage = Completer<void>();
        when(mockCRMRepository.getOpportunities()).thenAnswer(
          (_) async => (
            opportunities: [_deal(1, 'NEW')],
            endCursor: 'c',
            hasNextPage: true,
          ),
        );
        when(mockCRMRepository.getOpportunities(after: 'c')).thenAnswer((_) async {
          await slowPage.future;
          return (
            opportunities: [_deal(2, 'NEW')],
            endCursor: null,
            hasNextPage: false,
          );
        });
        when(mockCRMRepository.getOpportunities(search: 'x')).thenAnswer(
          (_) async => (
            opportunities: [_deal(3, 'NEW')],
            endCursor: null,
            hasNextPage: false,
          ),
        );
        final c = container();
        await c.read(opportunitiesProvider.future);
        final notifier = c.read(opportunitiesProvider.notifier);
        final loading = notifier.loadAll();
        await notifier.search('x');
        slowPage.complete();
        await loading;
        expect(c.read(opportunitiesProvider).value!.map((d) => d.id), ['d-3']);
      });

      test('a failed move restores only that deal', () async {
        servePages([_deal(1, 'NEW'), _deal(2, 'NEW')], size: 1);
        final failure = Completer<void>();
        when(mockCRMRepository.updateOpportunity('d-1', stage: 'BOOKED'))
            .thenAnswer((_) async {
          await failure.future;
          throw Exception('refused');
        });
        final c = container();
        await c.read(opportunitiesProvider.future);
        final notifier = c.read(opportunitiesProvider.notifier);
        final move = notifier.updateOpportunity('d-1', stage: 'BOOKED');
        final expectation = expectLater(move, throwsException);
        await notifier.loadAll();
        failure.complete();
        await expectation;
        final deals = c.read(opportunitiesProvider).value!;
        expect(deals.map((d) => (d.id, d.stage)), [('d-1', 'NEW'), ('d-2', 'NEW')]);
      });
    });
  });
}
