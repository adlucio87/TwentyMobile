import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mockito/mockito.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/domain/models/company.dart';
import 'package:pocketcrm/domain/models/contact.dart';
import 'package:pocketcrm/domain/services/business_card_parser.dart';
import 'package:pocketcrm/l10n/app_localizations.dart';
import 'package:pocketcrm/presentation/scan/scan_provider.dart';
import 'package:pocketcrm/presentation/scan/scan_review_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth/auth_service_test.mocks.dart';
import '../core/di/providers_test.mocks.dart';

class _ScannedCard extends ScanNotifier {
  @override
  ScanState build() => ScanState(
        status: ScanStatus.done,
        parsedData: const BusinessCardData(
          firstName: 'Jane',
          lastName: 'Smith',
          email: 'jane@acme.com',
          company: 'Acme',
          jobTitle: 'Engineer',
        ),
      );
}

void main() {
  late MockCRMRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = MockCRMRepository();
    when(repo.createContact(
      firstName: anyNamed('firstName'),
      lastName: anyNamed('lastName'),
      email: anyNamed('email'),
      phone: anyNamed('phone'),
    )).thenAnswer(
      (_) async => Contact(id: 'p1', firstName: 'Jane', lastName: 'Smith'),
    );
    when(repo.updateContact(
      any,
      companyId: anyNamed('companyId'),
      customFields: anyNamed('customFields'),
    )).thenAnswer(
      (_) async => Contact(id: 'p1', firstName: 'Jane', lastName: 'Smith'),
    );
  });

  void givenCompanies(List<Company> companies) => when(
        repo.getCompanies(search: 'Acme'),
      ).thenAnswer(
        (_) async =>
            (companies: companies, endCursor: null, hasNextPage: false),
      );

  Future<void> save(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const ScanReviewScreen()),
        GoRoute(
          path: '/contacts/:id',
          builder: (_, state) =>
              Scaffold(body: Text('contact ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          crmRepositoryProvider.overrideWith((ref) => Future.value(repo)),
          storageServiceProvider.overrideWithValue(MockStorageService()),
          scanNotifierProvider.overrideWith(_ScannedCard.new),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            // Resolved by the screens below the scanner in the real app.
            ref.watch(crmRepositoryProvider);
            return child!;
          },
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
  }

  testWidgets('links an existing company and stores the job title',
      (tester) async {
    givenCompanies([
      Company(id: 'c0', name: 'Acme Holding'),
      Company(id: 'c1', name: 'ACME'),
    ]);

    await save(tester);

    verifyNever(repo.createCompany(name: anyNamed('name')));
    verify(repo.updateContact(
      'p1',
      companyId: 'c1',
      customFields: {'jobTitle': 'Engineer'},
    )).called(1);
    expect(find.text('contact p1'), findsOneWidget);
  });

  testWidgets('creates the company when none has that name', (tester) async {
    givenCompanies([]);
    when(repo.createCompany(name: 'Acme'))
        .thenAnswer((_) async => Company(id: 'c2', name: 'Acme'));

    await save(tester);

    verify(repo.updateContact(
      'p1',
      companyId: 'c2',
      customFields: {'jobTitle': 'Engineer'},
    )).called(1);
  });

  testWidgets('a company failure keeps the contact and the job title',
      (tester) async {
    when(repo.getCompanies(search: 'Acme')).thenThrow(Exception('offline'));

    await save(tester);

    verify(repo.updateContact(
      'p1',
      companyId: null,
      customFields: {'jobTitle': 'Engineer'},
    )).called(1);
    expect(find.text('contact p1'), findsOneWidget);
    expect(
      find.text('Contact added, but company or job title could not be saved'),
      findsOneWidget,
    );
  });
}
