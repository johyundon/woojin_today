import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 휴대폰 설정에서 글자를 이보다 크게 키워도 앱에서는 여기서 멈춘다(사용자 제보로
/// 정함, 2026-12-23). 안드로이드 글자 크기의 마지막 단계(1.3배)와 같다.
const double maxTextScale = 1.3;

/// 휴대폰 설정 때문에 글자가 커진 배율. 보통이거나 더 작으면 1이라서, 이 값으로
/// 칸을 늘려도 보통 크기의 화면 모습은 바뀌지 않는다.
///
/// 안드로이드 14부터는 글자 크기마다 배율이 조금씩 달라서 본문 크기(14)로 잰다.
double textGrowth(BuildContext context) =>
    math.max(1, MediaQuery.textScalerOf(context).scale(14) / 14);

/// 높이가 고정된 칸에 더해 줄 높이. [textHeight]는 보통 크기일 때 그 칸 안에서
/// 글자가 차지하는 높이다.
double extraTextHeight(BuildContext context, double textHeight) =>
    textHeight * (textGrowth(context) - 1);
