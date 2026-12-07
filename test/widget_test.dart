import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/shared/widgets/progress_ring.dart';

void main() {
  testWidgets('ProgressRing renders with the given progress value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProgressRing(progress: 0.5)),
      ),
    );
    await tester.pumpAndSettle();

    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.value, 0.5);
  });

  testWidgets('ProgressRing 使用有限插值平滑推进并收敛', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProgressRing(progress: 0.8)),
      ),
    );

    await tester.pump();
    final initial = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(initial.value, lessThan(0.8));

    await tester.pumpAndSettle();
    final settled = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(settled.value, closeTo(0.8, 1e-6));
  });
}
