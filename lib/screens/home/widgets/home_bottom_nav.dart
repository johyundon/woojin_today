import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';

/// 하단 탭 번호. 보이는 자리와 상관없이 탭마다 고정이라, 여러 화면이 이 번호로
/// 탭을 구분한다.
abstract final class HomeTab {
  static const int timetable = 0;
  static const int me = 1;
  static const int today = 2;
  static const int todo = 3;
  static const int cafeteria = 4;
}

/// 다섯 탭 화면 아래의 탭 바. 오늘 / 시간표 / 학식 / 챙길 것 / 나 순서로 보인다.
/// 탭을 눌렀을 때 어디로 이동할지는 [onTap]이 [HomeTab] 번호로 받아 처리한다.
///
/// 아이콘은 Material Symbols Rounded이고, 선택된 탭은 안이 채워진 것을 그 화면의
/// 색 위에 얹는다.
class HomeBottomNav extends StatelessWidget {
  const HomeBottomNav({super.key, required this.selectedIndex, this.onTap});

  /// 지금 선택된 탭 번호.
  final int selectedIndex;
  final ValueChanged<int>? onTap;

  // 보이는 순서대로 나열한다.
  static const _items = [
    (index: HomeTab.today, icon: 'home', label: '오늘', color: Color(0xFFD3E6FF)),
    (
      index: HomeTab.timetable,
      icon: 'view_week',
      label: '시간표',
      color: Color(0xFFCDF1F5),
    ),
    (
      index: HomeTab.cafeteria,
      icon: 'restaurant',
      label: '학식',
      color: Color(0xFFFFD53D),
    ),
    (
      index: HomeTab.todo,
      icon: 'checklist',
      label: '챙길 것',
      color: Color(0xFFFFDCD3),
    ),
    (index: HomeTab.me, icon: 'person', label: '나', color: Color(0xFFC6B5FF)),
  ];

  /// 버튼을 모아 둘 최대 폭. 아이폰 세로 화면에서는 바가 이보다 좁아 아무것도
  /// 바뀌지 않고, 넓은 화면에서는 버튼 사이가 너무 벌어지지 않는다.
  static const double _maxButtonsWidth = 560;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      color: UiColors.page,
      child: SizedBox(
        height: 64 + extraTextHeight(context, 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxButtonsWidth),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _items)
                  Expanded(
                    child: _NavItem(
                      asset: item.index == selectedIndex
                          ? 'assets/icons/${item.icon}.svg'
                          : 'assets/icons/${item.icon}_outline.svg',
                      label: item.label,
                      color: item.color,
                      selected: item.index == selectedIndex,
                      onTap: () => onTap?.call(item.index),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.asset,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final String label;

  /// 선택됐을 때 아이콘 뒤에 까는 색.
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? UiColors.ink : UiColors.navOff;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable.icon(
        onTap: onTap,
        child: Container(
          // 아이콘과 글자 사이 빈 곳도 눌리게 투명 바탕을 깐다.
          color: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 54,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? color : color.withValues(alpha: 0),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: SvgPicture.asset(
                  asset,
                  width: 24,
                  height: 24,
                  colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: ink,
                  fontSize: 12,
                  height: 1.3,
                  letterSpacing: -0.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
