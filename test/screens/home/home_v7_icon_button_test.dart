// 홈·전체 위쪽의 동그란 아이콘 버튼: 누르기 쉬운 44×44이고, 새 알림이 있을 때만
// 빨간 점이 보인다.

import 'package:daejin_app/screens/home/widgets/home_top_icon_button.dart';
import 'package:daejin_app/theme/sky_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _dot = find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.decoration is BoxDecoration &&
      (w.decoration! as BoxDecoration).color == SkyColors.red,
);

void main() {
  testWidgets('44×44이고 알림 점이 보인다', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: HomeV7IconButton(
              asset: HomeV7IconButton.notificationsAsset,
              dot: true,
              onTap: () => taps++,
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(HomeV7IconButton)), const Size(44, 44));
    expect(_dot, findsOneWidget);

    await tester.tap(find.byType(HomeV7IconButton));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('알림이 없으면 빨간 점이 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeV7IconButton(
          asset: HomeV7IconButton.searchAsset,
          onTap: () {},
        ),
      ),
    );
    expect(_dot, findsNothing);
  });
}
