import 'package:flutter/material.dart';

/// Vertical rolling digit transition inspired by vitap-mate's `RollingText`.
///
/// Renders a fast static [Text] on initial mount and smoothly slides changed
/// characters up or down whenever [text] changes (e.g. switching categories,
/// refreshing stats, or adjusting attendance simulations).
class RollingText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  const RollingText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
  });

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText> {
  bool _hasChanged = false;
  bool _movingUp = true;

  @override
  void didUpdateWidget(covariant RollingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _hasChanged = true;
      _movingUp = _extractNumber(widget.text) >= _extractNumber(oldWidget.text);
    }
  }

  double _extractNumber(String input) {
    final buf = StringBuffer();
    for (final code in input.runes) {
      final ch = String.fromCharCode(code);
      if ((code >= 48 && code <= 57) || ch == '.' || ch == '-') {
        buf.write(ch);
      }
    }
    return double.tryParse(buf.toString()) ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final effectiveStyle = (widget.style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    if (!_hasChanged || disableAnimations) {
      return Text(
        widget.text,
        style: effectiveStyle,
        textAlign: widget.textAlign,
        maxLines: 1,
        softWrap: false,
      );
    }

    final chars = widget.text.split('');

    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < chars.length; i++)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == ValueKey<String>(
                  '${chars.length - i}_${chars[i]}',
                );
                final sign = _movingUp ? 1.0 : -1.0;
                final offsetTween = isIncoming
                    ? Tween<Offset>(
                        begin: Offset(0, 0.55 * sign),
                        end: Offset.zero,
                      )
                    : Tween<Offset>(
                        begin: Offset(0, -0.55 * sign),
                        end: Offset.zero,
                      );
                return ClipRect(
                  child: FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: offsetTween.animate(animation),
                      child: child,
                    ),
                  ),
                );
              },
              child: Text(
                chars[i],
                key: ValueKey<String>('${chars.length - i}_${chars[i]}'),
                style: widget.style,
                maxLines: 1,
                softWrap: false,
              ),
            ),
        ],
      ),
    );
  }
}
