import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/sky_colors.dart';
import '../../../widgets/mascot_sticker.dart';

/// 홈 맨 위의 큰 글씨와 우진이. [card]를 바로 아래에 두고, 우진이가 그 뒤에 서
/// 있는 것처럼 겹쳐 그린다.
///
/// [next]가 있으면 수업까지(수업 중이면 끝날 때까지) 남은 시간을, 없으면
/// [greeting]을 보여준다.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.next,
    required this.nowMinutes,
    required this.greeting,
    required this.card,
  });

  final TodayClass? next;

  /// 00:00부터 지금까지의 분.
  final int nowMinutes;
  final String greeting;
  final Widget card;

  /// 우진이 그림 폭. 그림 양옆이 비어 있어 보이는 몸은 이 절반쯤(약 148)이다.
  static const double _mascotWidth = 286;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          // 그림의 빈 가장자리(오른쪽 72, 위 83)를 뺀 자리.
          right: -48,
          top: -97,
          child: IgnorePointer(child: MascotImage(width: _mascotWidth)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              // 우진이 상반신이 카드 위로 보일 만큼은 늘 비워 둔다.
              constraints: const BoxConstraints(minHeight: 182),
              padding: const EdgeInsets.fromLTRB(24, 24, 188, 16),
              child: _headline(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: card,
            ),
          ],
        ),
      ],
    );
  }

  Widget _headline() {
    final item = next;
    if (item == null) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: Text(
          greeting,
          style: const TextStyle(
            color: SkyColors.navy,
            fontSize: 28,
            height: 1.32,
            letterSpacing: -1.1,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }
    final ongoing = nowMinutes >= item.slot.startMinutes;
    final minutes =
        (ongoing ? item.slot.endMinutes : item.slot.startMinutes) - nowMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ongoing ? '수업 끝날 때까지' : '다음 수업까지',
          style: const TextStyle(
            color: SkyColors.navy,
            fontSize: 17,
            height: 1.4,
            letterSpacing: -0.3,
            fontWeight: FontWeight.w700,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topLeft,
          child: Text.rich(_duration(minutes), maxLines: 1),
        ),
      ],
    );
  }

  /// 숫자는 크게, "시간"·"분"은 작게.
  static TextSpan _duration(int minutes) {
    const number = TextStyle(
      color: SkyColors.navy,
      fontSize: 84,
      height: 1.08,
      letterSpacing: -5,
      fontWeight: FontWeight.w800,
    );
    const unit = TextStyle(
      color: SkyColors.navy,
      fontSize: 36,
      letterSpacing: -0.7,
      fontWeight: FontWeight.w800,
    );
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return TextSpan(
      children: [
        if (hours > 0) ...[
          TextSpan(text: '$hours', style: number),
          TextSpan(text: rest == 0 ? '시간' : '시간 ', style: unit),
        ],
        if (hours == 0 || rest > 0) ...[
          TextSpan(text: '$rest', style: number),
          const TextSpan(text: '분', style: unit),
        ],
      ],
    );
  }
}
