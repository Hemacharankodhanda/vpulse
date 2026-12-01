import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vitap_pulse/core/common/widgets/pressable_scale.dart';
import 'package:vitap_pulse/core/common/widgets/pulse_card.dart';

void main() {
  testWidgets('PulseCard renders child and fires onTap with press feedback', (tester) async {
    bool tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PulseCard(
            onTap: () => tapped = true,
            child: const Text('Pulse Core'),
          ),
        ),
      ),
    );

    expect(find.text('Pulse Core'), findsOneWidget);
    expect(find.byType(PressableScale), findsOneWidget);

    await tester.tap(find.text('Pulse Core'));
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
  });
}
