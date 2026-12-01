import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/common/widgets/status_badge.dart';

void main() {
  testWidgets('StatusBadge smoke test', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: StatusBadge(label: 'SAFE', tone: BadgeTone.healthy),
      ),
    );

    expect(find.text('SAFE'), findsOneWidget);
  });
}
