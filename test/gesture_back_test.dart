import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:english_reading/core/theme/app_palette.dart';
import 'package:english_reading/shared/animations/page_transitions.dart';

const _detailKey = Key('gesture-back-detail');

Widget _testApp() {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('列表')),
        body: Center(
          child: ElevatedButton(
            key: const Key('open-detail'),
            onPressed: () => Navigator.of(context).push(
              GestureBackPage<Object?>(
                child: Container(
                  key: _detailKey,
                  color: AppPalette.paper,
                  child: const Center(child: Text('详情')),
                ),
              ).createRoute(context),
            ),
            child: const Text('打开详情'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _openDetail(WidgetTester tester) async {
  await tester.pumpWidget(_testApp());
  await tester.tap(find.byKey(const Key('open-detail')));
  await tester.pumpAndSettle();
  expect(find.byKey(_detailKey), findsOneWidget);
}

Offset _slideOffset(WidgetTester tester) {
  return tester
      .widget<SlideTransition>(find.byKey(const ValueKey<String>('gesture-back-slide')))
      .position
      .value;
}

void main() {
  testWidgets('右滑时页面跟手位移', (tester) async {
    await _openDetail(tester);
    expect(_slideOffset(tester), Offset.zero);

    final gesture = await tester.startGesture(const Offset(12, 400));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();

    expect(_slideOffset(tester).dx, greaterThan(0));
    expect(_slideOffset(tester).dy, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('中途反向拖动取消返回并回弹，pumpAndSettle 收敛', (tester) async {
    await _openDetail(tester);

    final gesture = await tester.startGesture(const Offset(12, 400));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(_slideOffset(tester).dx, greaterThan(0));

    await gesture.moveBy(const Offset(-120, 0));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byKey(_detailKey), findsOneWidget);
    expect(_slideOffset(tester), Offset.zero);
  });

  testWidgets('超过阈值松手后完成返回并收敛', (tester) async {
    await _openDetail(tester);

    final gesture = await tester.startGesture(const Offset(12, 400));
    await gesture.moveBy(const Offset(420, 0));
    await tester.pumpAndSettle();
    expect(_slideOffset(tester).dx, greaterThan(0));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byKey(_detailKey), findsNothing);
  });
}
