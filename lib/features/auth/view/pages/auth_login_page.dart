import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/common/widgets/app_card.dart';
import '../../../../core/common/widgets/pixel_loading.dart';
import '../../../../core/common/widgets/pixel_motion.dart';
import '../../../../core/common/widgets/pixel_shapes.dart';
import '../../../../core/common/widgets/pressable_scale.dart';
import '../../../../core/theme/radii.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../core/theme/tokens.dart';
import '../../viewmodel/auth_viewmodel.dart';

class AuthLoginPage extends ConsumerStatefulWidget {
  const AuthLoginPage({super.key});

  @override
  ConsumerState<AuthLoginPage> createState() => _AuthLoginPageState();
}

class _AuthLoginPageState extends ConsumerState<AuthLoginPage> {
  final TextEditingController _regController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _regController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final authState = ref.watch(authViewModelProvider);

    final isLoading = authState.isLoading;
    final authValue = switch (authState) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final isOtpRequired = authValue is AuthRequiresOtp;

    ref.listen<AsyncValue<AuthState>>(authViewModelProvider, (_, next) {
      if (next is AsyncError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error.toString()),
            backgroundColor: theme.colorScheme.error,
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: context.canvasColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gutter,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PixelEntrance(
                    index: 0,
                    child: PixelShapeBadge(
                      kind: PixelShapeKind.scallop12,
                      size: 74,
                      backgroundColor: colors.primaryContainer,
                      child: ClipPath(
                        clipper: const PixelShapeClipper(
                          kind: PixelShapeKind.squircle,
                        ),
                        child: Image.asset(
                          'assets/icons/app_logo.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Text(
                    'Pulse',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'VIT-AP Student Portal',
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 24),

                  AppCard(
                    padding: const EdgeInsets.all(22),
                    borderRadius: AppRadii.heroBorder,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isOtpRequired) ...[
                          Text(
                            'Sign In',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Direct VTOP connection with automatic CAPTCHA solving.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 18),

                          TextField(
                            controller: _regController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: _fieldDecoration(
                              context,
                              labelText: 'VTOP Username',
                              hintText: 'VTOP username',
                              prefixIcon: Icons.badge_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: _fieldDecoration(
                              context,
                              labelText: 'VTOP Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 18,
                                ),
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),

                          PressableScale(
                            onTap: isLoading ? null : _submitLogin,
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.pillBorder,
                              ),
                              child: Center(
                                child: isLoading
                                    ? PixelLoadingIndicator(
                                        size: 22,
                                        color: colors.onPrimary,
                                      )
                                    : Text(
                                        'Sign In via VTOP',
                                        style: TextStyle(
                                          color: colors.onPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ] else ...[
                          Text(
                            'One-Time Password',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Enter the 6-digit code dispatched to your registered email.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration(
                              context,
                              labelText: '6-digit OTP',
                              prefixIcon: Icons.pin_outlined,
                            ),
                          ),
                          const SizedBox(height: 18),
                          PressableScale(
                            onTap: isLoading
                                ? null
                                : () => _submitOtp(authValue.challenge),
                            child: Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                borderRadius: AppRadii.pillBorder,
                              ),
                              child: Center(
                                child: isLoading
                                    ? PixelLoadingIndicator(
                                        size: 22,
                                        color: colors.onPrimary,
                                      )
                                    : Text(
                                        'Verify OTP',
                                        style: TextStyle(
                                          color: colors.onPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 14,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Direct encrypted connection to VTOP portal',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String labelText,
    String? hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final colors = context.colors;
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: Icon(prefixIcon, size: 18, color: colors.primary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: context.surfaceWellColor,
      border: const OutlineInputBorder(
        borderRadius: AppRadii.inputBorder,
        borderSide: BorderSide.none,
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: AppRadii.inputBorder,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.inputBorder,
        borderSide: BorderSide(color: colors.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  void _submitLogin() {
    final reg = _regController.text.trim();
    final pass = _passwordController.text;

    if (reg.isEmpty || pass.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter VTOP username and password.'),
        ),
      );
      return;
    }

    ref.read(authViewModelProvider.notifier).login(
          registrationNumber: reg,
          password: pass,
        );
  }

  void _submitOtp(Map<String, dynamic> challenge) {
    final otp = _otpController.text.trim();
    if (otp.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter the OTP dispatched by VTOP.'),
        ),
      );
      return;
    }
    ref.read(authViewModelProvider.notifier).verifyOtp(
          challenge: challenge,
          otp: otp,
        );
  }
}
