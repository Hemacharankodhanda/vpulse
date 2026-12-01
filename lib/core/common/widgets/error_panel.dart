import 'package:flutter/material.dart';
import '../../errors/failure.dart';
import '../../theme/radii.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'pressable_scale.dart';

class ErrorPanel extends StatelessWidget {
  final Failure failure;
  final VoidCallback? onRetry;

  const ErrorPanel({
    super.key,
    required this.failure,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);

    final IconData icon = switch (failure) {
      NetworkFailure() => Icons.wifi_off_rounded,
      AuthenticationFailure() => Icons.lock_outline_rounded,
      OtpRequiredFailure() => Icons.pin_outlined,
      ServerFailure() => Icons.cloud_off_rounded,
      ParsingFailure() => Icons.data_array_rounded,
      _ => Icons.error_outline_rounded,
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: AppRadii.cardBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.error.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: colors.error),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  _titleForFailure(failure),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            failure.message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onErrorContainer,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: Alignment.centerRight,
              child: PressableScale(
                onTap: onRetry,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: colors.error,
                    borderRadius: AppRadii.pillBorder,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.refresh_rounded,
                        size: 15,
                        color: colors.onError,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Retry',
                        style: TextStyle(
                          color: colors.onError,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _titleForFailure(Failure failure) {
    return switch (failure) {
      NetworkFailure() => 'Network Issue',
      AuthenticationFailure() => 'Session Expired',
      OtpRequiredFailure() => 'Verification Required',
      ServerFailure() => 'Server Error',
      ParsingFailure() => 'Data Incompatibility',
      _ => 'Unable to Load Data',
    };
  }
}
