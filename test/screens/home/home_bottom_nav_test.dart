// 하단 탭 바: 홈·시간표·학식·일정·전체 다섯 개가 순서대로 보이고, 고른 탭만 검다.

import 'package:daejin_app/screens/home/widgets/home_bottom_nav.dart';
import 'package:daejin_app/theme/ui_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _labels = ['홈', '시간표', '학식', '일정', '전체'];

Future<void> _pump(
  WidgetTester tester,
  int selectedIndex, [
  ValueChanged<int>? onTap,
]) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      bottomNavigationBar: HomeBottomNav(
        selectedIndex: selectedIndex,
        onTap: onTap,
      ),
    ),
  ),
);

void main() {
  for (final (index, selected) in [
    (2, '홈'),
    (0, '시간표'),
    (4, '학식'),
    (3, '일정'),
    (1, '전체'),
  ]) {
    testWidgets('$selected 화면이면 $selected 탭만 검다', (tester) async {
      await _pump(tester, index);
      for (final label in _labels) {
        expect(
          tester.widget<Text>(find.text(label)).style?.color,
          label == selected ? UiColors.ink : UiColors.navOff,
          reason: label,
        );
      }
    });
  }

  testWidgets('홈·시간표·학식·일정·전체 순서로 보이고, 탭 번호는 그대로다', (tester) async {
    final tapped = <int>[];
    await _pump(tester, 2, tapped.add);

    final x = [for (final l in _labels) tester.getCenter(find.text(l)).dx];
    expect(x, [...x]..sort());

    for (final label in _labels) {
      await tester.tap(find.text(label));
    }
    expect(tapped, [2, 0, 4, 3, 1]);
  });

  testWidgets('짙은 그림 아래에서는 고른 탭이 하얗다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          bottomNavigationBar: HomeBottomNav(
            selectedIndex: HomeTab.today,
            background: Color(0xFF0A1450),
          ),
        ),
      ),
    );
    expect(tester.widget<Text>(find.text('홈')).style?.color, Colors.white);
  });
}
