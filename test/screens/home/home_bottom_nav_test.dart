// 하단 탭 바: 오늘·시간표·학식·챙길 것·나 다섯 개가 순서대로 보이고, 고른 탭만 진하다.

import 'package:daejin_app/screens/home/widgets/home_bottom_nav.dart';
import 'package:daejin_app/theme/ui_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _labels = ['오늘', '시간표', '학식', '챙길 것', '나'];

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
    (2, '오늘'),
    (0, '시간표'),
    (4, '학식'),
    (3, '챙길 것'),
    (1, '나'),
  ]) {
    testWidgets('$selected 화면이면 $selected 탭만 진하다', (tester) async {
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

  testWidgets('오늘·시간표·학식·챙길 것·나 순서로 보이고, 탭 번호는 그대로다', (tester) async {
    final tapped = <int>[];
    await _pump(tester, 2, tapped.add);

    final x = [for (final l in _labels) tester.getCenter(find.text(l)).dx];
    expect(x, [...x]..sort());

    for (final label in _labels) {
      await tester.tap(find.text(label));
    }
    expect(tapped, [2, 0, 4, 3, 1]);
  });
}
