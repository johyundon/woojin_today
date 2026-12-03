import 'package:daejin_app/screens/campus_map/widgets/map_mark_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in MapMarkKind.values) {
    testWidgets('$kind 표시가 정해진 그림 크기 안에 넘치지 않고 그려진다', (tester) async {
      final icon = mapMarkIcon(kind);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox.fromSize(size: icon.size, child: icon.child),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(icon.anchor.dx, inInclusiveRange(0, 1));
      expect(icon.anchor.dy, inInclusiveRange(0, 1));
    });
  }
}
