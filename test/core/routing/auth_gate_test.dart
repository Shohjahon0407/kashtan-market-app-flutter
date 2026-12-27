import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/routing/auth_gate.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';

const _user = AuthUser(
  id: 'u-1',
  phoneNumber: '+998901234567',
  firstName: '',
  lastName: '',
  role: UserRole.customer,
  isPhoneVerified: true,
  requiresOnboarding: false,
  missingFields: [],
);

class _Auth extends AuthController {
  _Auth({required this.authenticated});

  final bool authenticated;

  @override
  AuthState build() => authenticated
      ? const AuthState.authenticated(_user)
      : const AuthState.unauthenticated();
}

/// Kirish oynasi nega ochilgani («Faollik» → auth_prompt).
void main() {
  late List<bool> answers;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    bool authenticated = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    answers = [];
    final container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        authControllerProvider.overrideWith(
          () => _Auth(authenticated: authenticated),
        ),
        recommendationsApiProvider.overrideWithValue(FakeRecommendationsApi()),
      ],
    );
    addTearDown(container.dispose);
    Widget button(String label, String? reason) => Consumer(
      builder: (context, ref, _) => TextButton(
        onPressed: () async => answers.add(
          await requireAuthentication(context, ref, reason: reason),
        ),
        child: Text(label),
      ),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: Column(
              children: [button('sababli', 'order'), button('sababsiz', null)],
            ),
          ),
        ),
        GoRoute(
          path: '/auth/phone',
          builder: (_, _) => const Scaffold(body: Text('KIRISH')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  List<Map<String, Object?>> prompts(ProviderContainer container) => container
      .read(interactionTrackerProvider)
      .pending
      .where((e) => e['name'] == 'auth_prompt')
      .toList();

  testWidgets('oyna ochilganda sabab bir marta yoziladi', (tester) async {
    final container = await pump(tester);
    // Ikki marta tez bosilsa ham bitta oyna, bitta yozuv.
    await tester.tap(find.text('sababli'));
    await tester.tap(find.text('sababli'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('KIRISH'), findsOneWidget);
    expect(prompts(container).single['props'], {'reason': 'order'});

    // Oyna yopilib qayta ochilsa — yangi yozuv.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(answers, everyElement(isFalse));
    await tester.tap(find.text('sababsiz'));
    await tester.pumpAndSettle();
    expect(prompts(container), hasLength(2));
    expect(prompts(container).last.containsKey('props'), isFalse);
  });

  testWidgets('kirgan foydalanuvchida oyna ham, yozuv ham yo‘q', (
    tester,
  ) async {
    final container = await pump(tester, authenticated: true);
    await tester.tap(find.text('sababli'));
    await tester.pumpAndSettle();
    expect(answers, [true]);
    expect(find.text('KIRISH'), findsNothing);
    expect(prompts(container), isEmpty);
  });
}
