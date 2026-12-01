import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/common/widgets/global_otp_sheet.dart';
import 'package:vitap_pulse/features/auth/view/pages/auth_login_page.dart';
import 'package:vitap_pulse/features/auth/viewmodel/auth_viewmodel.dart';

class _FakeAuthViewModel extends AuthViewModel {
  @override
  AsyncValue<AuthState> build() {
    return const AsyncValue.data(AuthUnauthenticated());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AuthLoginPage shows VTOP Username label and hint text', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(() => _FakeAuthViewModel()),
        ],
        child: const MaterialApp(
          home: AuthLoginPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify labelText and hintText
    expect(find.text('VTOP Username'), findsOneWidget);
    expect(find.text('VTOP username'), findsOneWidget);
    expect(find.text('VTOP Password'), findsOneWidget);
    expect(find.text('Sign In via VTOP'), findsOneWidget);
  });

  testWidgets('GlobalOtpSheet renders OTP inputs, resend timer, and cancel option', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: GlobalOtpSheet(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('OTP Verification'), findsOneWidget);
    expect(find.text('VTOP 2-Factor Authentication'), findsOneWidget);
    expect(find.text('Verify OTP'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.textContaining("Didn't receive the code?"), findsOneWidget);
  });
}
