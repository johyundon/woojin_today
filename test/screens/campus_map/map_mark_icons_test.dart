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

  test('끝이 뾰족한 핀(건물·장소·도착)은 예전 크기의 60%로 줄인다', () {
    expect(
      mapMarkIcon(MapMarkKind.selectedBuilding).size,
      const Size(56, 60) * 0.6,
    );
    expect(mapMarkIcon(MapMarkKind.place).size, const Size(40, 40) * 0.6);
    expect(mapMarkIcon(MapMarkKind.routeEnd).size, const Size(56, 60) * 0.6);
  });

  test('점 모양(출발·내 위치)은 크기를 그대로 둔다', () {
    expect(mapMarkIcon(MapMarkKind.routeStart).size, const Size(32, 32));
    expect(mapMarkIcon(MapMarkKind.myLocation).size, const Size(36, 36));
  });
}
