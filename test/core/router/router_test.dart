import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:pocketcrm/core/auth/auth_service.dart';
import 'package:pocketcrm/core/di/providers.dart';
import 'package:pocketcrm/core/router/router.dart';
import 'package:pocketcrm/l10n/app_localizations.dart';
import 'package:pocketcrm/presentation/onboarding/otp_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_service_test.mocks.dart';

/// Email session with 2FA whose access token expired: renewing it leaves a
/// pending login that needs a new code.
class _Expired2FAAuthService extends Fake implements AuthService {
  _Expired2FAAuthService(this.values);

  final Map<String, String> values;
  int refreshCalls = 0;

  @override
  Future<bool> isTokenExpired() async => true;

  @override
  Future<bool> refreshAccessToken() async {
    refreshCalls++;
    values['pending_2fa_login_token'] = 'login-$refreshCalls';
    values['pending_2fa_auth_method'] = 'email';
    return false;
  }
}

void main() {
  testWidgets('an expired 2FA session lands on the OTP screen without looping',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final values = {
      'api_token': 'expired',
      'instance_url': 'https://crm.example.com',
      'auth_method': 'email',
    };
    final storage = MockStorageService();
    when(storage.read(key: anyNamed('key'))).thenAnswer(
      (call) async => values[call.namedArguments[#key]],
    );
    when(storage.delete(key: anyNamed('key'))).thenAnswer((call) async {
      values.remove(call.namedArguments[#key]);
    });
    final authService = _Expired2FAAuthService(values);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          authServiceProvider.overrideWithValue(authService),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            routerConfig: ref.watch(appRouterProvider),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(OtpScreen), findsOneWidget);
    expect(authService.refreshCalls, 1);
  });
}
