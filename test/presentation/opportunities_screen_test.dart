import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/opportunity.dart';
import 'package:pocketcrm/presentation/opportunities/opportunities_screen.dart';

import '../core/di/providers_test.mocks.dart';
import '../helpers/localized_app.dart';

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
  });
}
