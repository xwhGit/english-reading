import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/shared/widgets/app_tab_bar.dart';

class _TabHost extends StatefulWidget {
  const _TabHost();

  @override
  State<_TabHost> createState() => _TabHostState();
}

class _TabHostState extends State<_TabHost> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: AppTabBar(
          selectedIndex: _index,
          onTap: (index) => setState(() => _index = index),
        ),
      ),
    );
  }
}

AnimatedPositioned _indicator(WidgetTester tester) {
  return tester.widget<AnimatedPositioned>(
    find.byKey(const Key('app-tab-indicator')),
  );
}

void main() {
  testWidgets('Tab 指示器随选中项滑动并在 220ms 后收敛', (tester) async {
    await tester.pumpWidget(const _TabHost());
    expect(_indicator(tester).duration, const Duration(milliseconds: 220));

    final initialLeft = _indicator(tester).left!;
    await tester.tap(find.byKey(const ValueKey<String>('tab-vocabulary')));
    await tester.pump(const Duration(milliseconds: 80));

    final midLeft = _indicator(tester).left!;
    expect(midLeft, greaterThan(initialLeft));

    await tester.pumpAndSettle();
    final settledLeft = _indicator(tester).left!;
    expect(settledLeft, closeTo(initialLeft + 2 * 200, 1e-6));
    expect(_indicator(tester).curve, Curves.easeOutCubic);
  });

  testWidgets('Tab 语义选中态跟随路由分支索引', (tester) async {
    await tester.pumpWidget(const _TabHost());
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey<String>('tab-home')))
          .properties
          .selected,
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey<String>('tab-settings')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(find.byKey(const ValueKey<String>('tab-settings')))
          .properties
          .selected,
      isTrue,
    );
  });
}
