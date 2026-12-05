import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/vtop/vtop_service.dart';
import '../../theme/radii.dart';
import '../../theme/status_colors.dart';
import '../../theme/tokens.dart';
import 'liquid_glass.dart';
import 'pixel_loading.dart';
import 'pixel_shapes.dart';
import 'pressable_scale.dart';

Future<void> showGlobalOtpBottomSheet({required BuildContext context}) {
  return showModalBottomSheet<void>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const GlobalOtpSheet(),
  );
}

class GlobalOtpSheet extends ConsumerStatefulWidget {
  const GlobalOtpSheet({super.key});

  @override
  ConsumerState<GlobalOtpSheet> createState() => _GlobalOtpSheetState();
}

class _GlobalOtpSheetState extends ConsumerState<GlobalOtpSheet>
    with WidgetsBindingObserver {
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isSubmitting = false;
  bool _isResending = false;
  String? _errorMessage;
  bool _resendSuccess = false;

  Timer? _cooldownTimer;
  int _remainingSeconds = 60;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCooldown();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldownTimer?.cancel();
    _pinController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_focusNode.hasFocus) {
          SystemChannels.textInput.invokeMethod<void>('TextInput.show');
        } else {
          _focusNode.requestFocus();
        }
      });
    }
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() {
      _remainingSeconds = seconds;
    });
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _remainingSeconds--;
      });
      if (_remainingSeconds <= 0) {
        timer.cancel();
        _cooldownTimer = null;
      }
    });
  }

  Future<void> _submitOtp() async {
    final pin = _pinController.text.replaceAll(RegExp(r'\s+'), '');
    if (pin.isEmpty) {
      setState(() => _errorMessage = 'Please enter the OTP.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final vtopService = ref.read(vtopClientServiceProvider);
      await vtopService.submitLoginOtp(pin);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        _pinController.clear();
        setState(() {
          _isSubmitting = false;
          _errorMessage =
              e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        });
        _focusNode.requestFocus();
      }
    }
  }

  Future<void> _resendOtp() async {
    if (_remainingSeconds > 0 || _isResending) return;

    setState(() {
      _isResending = true;
      _errorMessage = null;
      _resendSuccess = false;
    });

    try {
      final vtopService = ref.read(vtopClientServiceProvider);
      await vtopService.resendLoginOtp();
      if (mounted) {
        setState(() {
          _isResending = false;
          _resendSuccess = true;
        });
        _startCooldown(60);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isResending = false;
          _errorMessage =
              e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        });
      }
    }
  }

  Future<void> _handleCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Verification?'),
        content: const Text(
          'Canceling OTP verification will stop the current request and you will need to try again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final vtopService = ref.read(vtopClientServiceProvider);
      vtopService.cancelOtp();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final statusColors = theme.extension<StatusColors>() ?? StatusColors.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleCancel();
      },
      child: LiquidGlassSheet(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 8,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    PixelShapeBadge(
                      kind: PixelShapeKind.clover4,
                      size: 44,
                      backgroundColor: colors.primaryContainer,
                      icon: Icons.shield_outlined,
                      iconSize: 20,
                      iconColor: colors.onPrimaryContainer,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OTP Verification',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          'VTOP 2-Factor Authentication',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: _handleCancel,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Cancel',
                ),
              ],
            ),
            const SizedBox(height: 16),

            Text(
              'VTOP has dispatched a verification OTP to your registered email/mobile. Enter it exactly as shown (case-sensitive).',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),

            if (_errorMessage != null) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: statusColors.destructiveContainer,
                  borderRadius: AppRadii.innerBorder,
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        size: 16, color: statusColors.onDestructiveContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 12,
                          color: statusColors.onDestructiveContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (_resendSuccess) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: statusColors.healthyContainer,
                  borderRadius: AppRadii.innerBorder,
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline,
                        size: 16, color: statusColors.onHealthyContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'A new OTP has been requested from VTOP.',
                        style: TextStyle(
                          fontSize: 12,
                          color: statusColors.onHealthyContainer,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            TextField(
              controller: _pinController,
              focusNode: _focusNode,
              keyboardType: TextInputType.visiblePassword,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              inputFormatters: [
                LengthLimitingTextInputFormatter(24),
              ],
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 3,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: 'Enter VTOP OTP',
                hintStyle: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.45),
                ),
                filled: true,
                fillColor: context.surfaceWellColor,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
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
              ),
              onSubmitted: (_) => _submitOtp(),
            ),
            const SizedBox(height: 18),

            PressableScale(
              onTap: _isSubmitting ? null : _submitOtp,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: colors.primary,
                  borderRadius: AppRadii.pillBorder,
                ),
                child: Center(
                  child: _isSubmitting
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
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  "Didn't receive the code? ",
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (_remainingSeconds > 0)
                  Text(
                    'Resend in ${_remainingSeconds}s',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceVariant,
                    ),
                  )
                else
                  GestureDetector(
                    onTap: _isResending ? null : _resendOtp,
                    child: Text(
                      _isResending ? 'Requesting...' : 'Resend OTP',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: colors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
