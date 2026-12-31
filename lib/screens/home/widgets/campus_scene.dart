import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../widgets/mascot_sticker.dart';

/// 홈 배경 그림의 때와 계절. 낮은 6시부터 18시 전까지, 눈은 12월부터 2월까지다.
enum CampusSceneTone {
  day(
    sky: [
      Color(0xFFE5381F),
      Color(0xFFF4511E),
      Color(0xFFFF8A1F),
      Color(0xFFFFC93C),
    ],
    ground: Color(0xFF4B1140),
    accent: Colors.white,
  ),
  night(
    sky: [
      Color(0xFF120B3F),
      Color(0xFF2C1670),
      Color(0xFF5B2596),
      Color(0xFFA03C9C),
    ],
    ground: Color(0xFF190A38),
    accent: Color(0xFFFFD34D),
  ),
  snowDay(
    sky: [
      Color(0xFF0B3FC4),
      Color(0xFF1557E6),
      Color(0xFF2F86FF),
      Color(0xFF6DB4FF),
    ],
    ground: Color(0xFF0B2A86),
    accent: Color(0xFFFFD34D),
  ),
  snowNight(
    sky: [
      Color(0xFF0A1450),
      Color(0xFF14226F),
      Color(0xFF1B2F9C),
      Color(0xFF4A62E0),
    ],
    ground: Color(0xFF0A1450),
    accent: Color(0xFFFFD34D),
  );

  const CampusSceneTone({
    required this.sky,
    required this.ground,
    required this.accent,
  });

  factory CampusSceneTone.at(DateTime now) {
    final isDay = now.hour >= 6 && now.hour < 18;
    final snow = now.month == 12 || now.month <= 2;
    return switch ((isDay, snow)) {
      (true, false) => day,
      (false, false) => night,
      (true, true) => snowDay,
      (false, true) => snowNight,
    };
  }

  /// 위에서 아래로 하늘색.
  final List<Color> sky;

  /// 하단 탭 바와 흰 말풍선 글자의 짙은 색.
  final Color ground;

  /// 우진이 말풍선 색.
  final Color accent;

  String get _asset => switch (this) {
    day => 'day',
    night => 'night',
    snowDay => 'snow_day',
    snowNight => 'snow_night',
  };
}

/// 캠퍼스 그림. 강의동 위에 [place]를, 길 앞에 선 우진이 옆에 [action]을 붙인다.
/// 폭과 높이에 맞춰 크기를 바꾸고, 옆이 남으면 언덕이 이어진다.
///
/// 그림은 docs/design/campus_scene.py로 만든다. 자리는 폭 390, 높이 [height] 기준이다.
class CampusScene extends StatelessWidget {
  const CampusScene({
    super.key,
    required this.tone,
    required this.action,
    this.place,
  });

  final CampusSceneTone tone;
  final Widget action;
  final Widget? place;

  static const double height = 460;
  static const double _width = 1790;

  /// 바닥에서 지붕 꼭대기까지.
  static const double _roof = 398;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = [
        box.maxWidth / 390,
        box.maxHeight / height,
        1.5,
        // 낮은 화면에서도 지붕 위 말풍선이 들어갈 자리를 남긴다.
        if (this.place != null) (box.maxHeight - 60) / _roof,
      ].reduce(min);
      final center = box.maxWidth / 2;
      double x(double at) => center + (at - 195) * scale;
      final place = this.place;
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: center - _width / 2 * scale,
            bottom: 0,
            child: SvgPicture.asset(
              'assets/images/scene/${tone._asset}.svg',
              width: _width * scale,
              height: height * scale,
              excludeFromSemantics: true,
            ),
          ),
          Positioned(
            left: x(98),
            bottom: 22 * scale,
            child: MascotFigure(height: 131 * scale),
          ),
          if (place != null)
            // 지붕 꼭대기 바로 위.
            Positioned.fill(
              bottom: _roof * scale,
              top: null,
              child: _Pin(at: x(137), child: place),
            ),
          Positioned(
            left: x(196),
            right: 12,
            bottom: 78 * scale,
            child: Align(alignment: Alignment.bottomLeft, child: action),
          ),
        ],
      );
    },
  );
}

/// [at]을 가리키는 흰 말풍선. 글이 길어도 화면 밖으로 나가지 않는다.
class _Pin extends StatelessWidget {
  const _Pin({required this.at, required this.child});

  final double at;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: at - 6,
        bottom: 0,
        child: Transform.rotate(
          angle: pi / 4,
          child: Container(width: 12, height: 12, color: Colors.white),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: _CenteredAt(at: at - 12, child: child),
      ),
    ],
  );
}

/// 폭 안에서 [at]에 가운데를 맞추되, 넘치면 안으로 민다.
class _CenteredAt extends SingleChildRenderObjectWidget {
  const _CenteredAt({required this.at, required super.child});

  final double at;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCenteredAt(at);

  @override
  void updateRenderObject(BuildContext context, _RenderCenteredAt box) =>
      box.at = at;
}

class _RenderCenteredAt extends RenderShiftedBox {
  _RenderCenteredAt(this._at) : super(null);

  double _at;
  set at(double value) {
    if (_at == value) return;
    _at = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!
      ..layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(Size(constraints.maxWidth, child.size.height));
    (child.parentData! as BoxParentData).offset = Offset(
      (_at - child.size.width / 2).clamp(0, size.width - child.size.width),
      0,
    );
  }
}
