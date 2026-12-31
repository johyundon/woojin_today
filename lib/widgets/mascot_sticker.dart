import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/ui_colors.dart';

/// 마스코트("우진이")를 다이컷 스티커처럼 보여주는 위젯.
///
/// 그림자(아래쪽으로 은은하게) → 흰 테두리(실루엣을 8방향으로 살짝씩 겹쳐
/// 찍어 두께가 일정하게) → 본 이미지 순으로 쌓는다. 블러만으로 흰 테두리를
/// 만들면 뿌연 후광처럼 보여서(스플래시 화면에서 확인된 문제) 대신 이 방식을
/// 쓴다. 오프셋은 [width] 190을 기준으로 잡은 값이라, 다른 크기로 쓸 때도
/// 비례해서 자동으로 맞춰진다.
class MascotSticker extends StatelessWidget {
  const MascotSticker({super.key, this.width = 190, this.angle = -0.12});

  /// 이미지 폭. 그림자/테두리 두께가 이 값에 비례해서 커지거나 작아진다.
  final double width;

  /// 라디안 단위 기울기. 음수면 왼쪽, 양수면 오른쪽으로 기운다.
  final double angle;

  static const _referenceWidth = 190.0;
  static const _borderOffsets = [
    Offset(4, 0),
    Offset(2.8, 2.8),
    Offset(0, 4),
    Offset(-2.8, 2.8),
    Offset(-4, 0),
    Offset(-2.8, -2.8),
    Offset(0, -4),
    Offset(2.8, -2.8),
  ];

  @override
  Widget build(BuildContext context) {
    final scale = width / _referenceWidth;
    final image = MascotImage(width: width);

    return Transform.rotate(
      angle: angle,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 2 * scale,
            top: 18 * scale,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: 0.22),
                BlendMode.srcIn,
              ),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: 9 * scale,
                  sigmaY: 9 * scale,
                ),
                child: image,
              ),
            ),
          ),
          for (final offset in _borderOffsets)
            Transform.translate(
              offset: offset * scale,
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Colors.white,
                  BlendMode.srcIn,
                ),
                child: image,
              ),
            ),
          image,
        ],
      ),
    );
  }
}

/// 마스코트 그림 자체. 원본 벡터(docs/design/mascot_wave.svg)는 곡선이 많아
/// 읽는 데 30ms쯤 걸리고 [MascotSticker]가 열 번 겹쳐 그리므로, 폭 900px 그림으로
/// 바꿔 둔 것을 보여 줄 크기에 맞춰 읽는다.
class MascotImage extends StatelessWidget {
  const MascotImage({super.key, required this.width});

  final double width;

  static const _heightRatio = 2784 / 2232;

  @override
  Widget build(BuildContext context) {
    final pixels = (width * MediaQuery.devicePixelRatioOf(context)).ceil();
    return Image.asset(
      'assets/images/mascot_wave.webp',
      width: width,
      // 그림을 읽기 전에도 자리가 잡혀 있게 높이를 정해 둔다.
      height: width * _heightRatio,
      cacheWidth: pixels < 900 ? pixels : null,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// 둘레에 빈 곳이 없는 마스코트. [height]가 실제로 보이는 키다. 로그인 화면의
/// 원래 캐릭터 그림에서 바탕만 지운 것이라 선이 또렷하다.
class MascotFigure extends StatelessWidget {
  const MascotFigure({super.key, required this.height});

  final double height;

  static const _ratio = 436 / 664;

  @override
  Widget build(BuildContext context) {
    final pixels = (height * MediaQuery.devicePixelRatioOf(context)).ceil();
    return Image.asset(
      'assets/images/woojin.png',
      height: height,
      // 그림을 읽기 전에도 자리가 잡혀 있게 폭을 정해 둔다.
      width: height * _ratio,
      cacheHeight: pixels < 664 ? pixels : null,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// 동그란 파란 바탕에 담은 마스코트 얼굴.
class MascotFace extends StatelessWidget {
  const MascotFace({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      color: UiColors.blue,
      shape: BoxShape.circle,
    ),
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxWidth: double.infinity,
      maxHeight: double.infinity,
      child: Padding(
        padding: EdgeInsets.only(top: size * 0.06),
        child: MascotFigure(height: size * 1.7),
      ),
    ),
  );
}
