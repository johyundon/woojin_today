// 홈의 길: 긴 과목명이 작은 폰과 큰 글자에서도 넘치지 않고, 끝낸 개수를 알려 준다.

import 'package:daejin_app/screens/home/widgets/guide_path.dart';
import 'package:daejin_app/theme/ui_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

GuideStop _stop(String id, {bool done = false}) => GuideStop(
  id: id,
  title: '마이크로임베디드프로그래밍및실습',
  subtitle: '10:45, 산학협력관및창업보육센터 1301',
  icon: Icons.school_rounded,
  field: UiColors.purple,
  banner: Text('칸 $id'),
  onTap: () {},
  done: done,
);

void main() {
  setUpAll(() async {
    final loader = FontLoader('SUIT');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      loader.addFont(rootBundle.load('assets/fonts/SUIT-$w.otf'));
    }
    await loader.load();
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('긴 과목명도 넘치지 않는다(폭 $width, 글자 $scale배)', (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final current in [1, 2]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(fontFamily: 'SUIT'),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: DayGuide(
                    stops: [_stop('a', done: true), _stop('b'), _stop('c')],
                    current: current,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        expect(find.text('1/3'), findsOneWidget);
        expect(find.text('칸 c'), findsOneWidget);
        expect(find.text('칸 b'), findsNothing);
      });
    }
  }
}
