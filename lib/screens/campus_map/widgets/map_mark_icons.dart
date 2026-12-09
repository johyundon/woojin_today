import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../campus_map_colors.dart';

/// 지도 위에 올리는 표시의 종류.
enum MapMarkKind {
  /// 장소 종류 칩으로 띄우는 장소 핀(지금은 칩이 없어 보이지 않는다).
  place,

  /// 기본 화면에서 고른 건물(파란 마름모 안 흰 학사모).
  selectedBuilding,

  /// 길안내 출발 건물(흰 원에 파란 테두리).
  routeStart,

  /// 길안내 도착 건물(파란 물방울 핀).
  routeEnd,

  /// 현재 위치(옅은 파란 원 위 흰 테두리 파란 점).
  myLocation,
}

/// 지도 표시 그림 하나. [child]를 [size] 크기 그림으로 만들어 지도에 올리고,
/// 그림 안의 [anchor](왼쪽 위 0,0 ~ 오른쪽 아래 1,1) 자리가 좌표에 온다.
typedef MapMarkIcon = ({Widget child, Size size, Offset anchor});

/// 핀(건물·장소·도착)과 출발 점을 예전 크기에서 얼마로 줄일지. 동료
/// 피드백(2026-12-09) "핀이 크다"로 70% → 그래도 커서 60%. 출발 점도 도착
/// 핀보다 커 보여 60%로 맞췄다(2026-12-09). 내 위치 점은 그대로.
const double mapPinScale = 0.6;

const _scaledKinds = {
  MapMarkKind.place,
  MapMarkKind.selectedBuilding,
  MapMarkKind.routeStart,
  MapMarkKind.routeEnd,
};

/// 지도에 올릴 표시 그림. 핀은 [mapPinScale]만큼 통째로 줄인다(모양·여백
/// 비율이 그대로라 [anchor]도 그대로 맞는다).
MapMarkIcon mapMarkIcon(MapMarkKind kind) {
  final base = _baseMarkIcon(kind);
  if (!_scaledKinds.contains(kind)) return base;
  return (
    child: FittedBox(
      child: SizedBox.fromSize(size: base.size, child: base.child),
    ),
    size: base.size * mapPinScale,
    anchor: base.anchor,
  );
}

/// 예전 웹 지도에서 HTML로 그리던 표시를 같은 크기·색·그림자로 다시 그린다.
/// 그림자가 잘리지 않게 그림 둘레에 여백을 두고, 그만큼 [anchor]를 맞췄다.
MapMarkIcon _baseMarkIcon(MapMarkKind kind) => switch (kind) {
  MapMarkKind.place => (
    child: const Icon(
      Icons.location_on,
      color: CampusMapColors.accent,
      size: 40,
    ),
    size: const Size(40, 40),
    anchor: const Offset(0.5, 1),
  ),
  // 예전: 44×52 칸 위쪽(6px 아래)에 32px 둥근 네모를 45° 돌린 마름모,
  // 칸 아래 끝이 좌표. 여백 좌우 6·위아래 4를 더해 56×60.
  MapMarkKind.selectedBuilding => (
    child: const Padding(
      padding: EdgeInsets.fromLTRB(6, 4, 6, 4),
      child: _SelectedBuildingPin(),
    ),
    size: const Size(56, 60),
    anchor: const Offset(0.5, 56 / 60),
  ),
  // 예전: 14px 흰 원 + 파란 테두리 5px(전체 24px), 가운데가 좌표.
  MapMarkKind.routeStart => (
    child: const Center(child: _RouteStartDot()),
    size: const Size(32, 32),
    anchor: const Offset(0.5, 0.5),
  ),
  // 예전: 아래 여백 4px 위에 28px(+흰 테두리 3px) 물방울을 -45° 돌린 핀,
  // 칸 아래 끝이 좌표. 돌린 모양이 위로 7px 넘치니 위 여백을 10으로 둔다.
  MapMarkKind.routeEnd => (
    child: const Padding(
      padding: EdgeInsets.only(top: 10),
      child: Align(alignment: Alignment.topCenter, child: _RouteEndPin()),
    ),
    size: const Size(56, 60),
    anchor: const Offset(0.5, 48 / 60),
  ),
  // 예전: 28px 옅은 파란 원 가운데 14px 파란 점(+흰 테두리 3px).
  MapMarkKind.myLocation => (
    child: const Center(child: _MyLocationDot()),
    size: const Size(36, 36),
    anchor: const Offset(0.5, 0.5),
  ),
};

const _accent = CampusMapColors.accent;

class _SelectedBuildingPin extends StatelessWidget {
  const _SelectedBuildingPin();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 52,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _accent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    offset: const Offset(0, 2),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Transform.rotate(
                angle: -math.pi / 4,
                child: const Icon(Icons.school, color: Colors.white, size: 20),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteStartDot extends StatelessWidget {
  const _RouteStartDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: _accent, width: 5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            offset: const Offset(0, 1),
            blurRadius: 4,
          ),
        ],
      ),
    );
  }
}

class _RouteEndPin extends StatelessWidget {
  const _RouteEndPin();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Transform.rotate(
        angle: -math.pi / 4,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: _accent,
            border: Border.all(color: Colors.white, width: 3),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(17),
              topRight: Radius.circular(17),
              bottomRight: Radius.circular(17),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                offset: const Offset(0, 2),
                blurRadius: 6,
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Container(
            width: 9,
            height: 9,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xFF0A78E6).withValues(alpha: 0.18),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: _accent,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              offset: const Offset(0, 1),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }
}
