import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../../../widgets/pressable.dart';

/// 홈 화면 상단의 원형 아이콘 버튼(검색/알림). [dot]이 true면 오른쪽 위에 작은
/// 점(읽지 않은 알림 등 표시)을 겹쳐 보여준다. 누르면 살짝 작아졌다 튕기듯
/// 돌아오고 가볍게 진동한다([Pressable.icon]).
class HomeTopIconButton extends StatelessWidget {
  const HomeTopIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.dot = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Pressable.icon(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          color: AppColors.cobaltDeep,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            if (dot)
              Positioned(
                top: 9,
                right: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AppColors.blushPink,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 홈·전체 화면 위쪽의 아이콘 버튼(검색/알림, 44×44). [dot]이 true면
/// 오른쪽 위에 빨간 점을 겹친다. [HomeTopIconButton]은 셔틀 화면 뒤로가기로도
/// 쓰여서 따로 둔다.
class HomeV7IconButton extends StatelessWidget {
  const HomeV7IconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.dot = false,
    this.semanticLabel,
    this.color = UiColors.ink,
  });

  static const searchIcon = Icons.search_rounded;
  static const notificationsIcon = Icons.notifications_none_rounded;

  final IconData icon;
  final VoidCallback onTap;
  final bool dot;
  final String? semanticLabel;

  /// 색 화면 위에서는 그 화면의 글자색을 쓴다.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Pressable.icon(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          color: Colors.transparent,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 27, color: color),
              if (dot)
                Positioned(
                  top: 9,
                  right: 9,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: UiColors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
