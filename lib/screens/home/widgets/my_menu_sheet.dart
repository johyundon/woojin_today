import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../home_enums.dart';

/// MY 탭: 아바타 메뉴와 같은 항목(내 정보/이용약관/개인정보 처리방침/로그아웃)을 보여주는 바텀시트 본문.
/// 항목마다 연한 회색 칸 + 아이콘 칸 + 화살표로 보여주고, 로그아웃만 빨간색으로
/// 구분한다.
class MyMenuSheet extends StatelessWidget {
  const MyMenuSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDDE0E4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const _MenuTile(
              icon: Icons.person_rounded,
              label: '내 정보',
              action: AvatarMenuAction.myInfo,
            ),
            const SizedBox(height: 10),
            const _MenuTile(
              icon: Icons.description_rounded,
              label: '이용약관',
              action: AvatarMenuAction.terms,
            ),
            const SizedBox(height: 10),
            const _MenuTile(
              icon: Icons.privacy_tip_rounded,
              label: '개인정보 처리방침',
              action: AvatarMenuAction.privacy,
            ),
            const SizedBox(height: 10),
            const _MenuTile(
              icon: Icons.logout_rounded,
              label: '로그아웃',
              action: AvatarMenuAction.logout,
              danger: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatefulWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.action,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final AvatarMenuAction action;
  final bool danger;

  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  // 손가락을 대고 있는 동안만 true. 칸을 살짝 줄여 눌렸다는 걸 보여준다.
  bool _pressed = false;
  // 탭이 끝난 뒤 메뉴가 닫히기 전까지 true. 짧게 톡 쳐도 줄어든 모습이
  // 보이도록 손을 뗀 뒤에도 잠깐 줄어든 상태를 유지한다.
  bool _tapped = false;

  Future<void> _onTap() async {
    if (_tapped) return;
    setState(() => _tapped = true);
    await Future.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    Navigator.of(context).pop(widget.action);
  }

  @override
  Widget build(BuildContext context) {
    final icon = widget.icon;
    final label = widget.label;
    final danger = widget.danger;
    return AnimatedScale(
      scale: _pressed || _tapped ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: Material(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onTap: _onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: danger ? _dangerSoft : AppColors.blueSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: danger ? _accentRed : AppColors.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: danger ? _accentRed : AppColors.textStrong,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: danger ? _accentRed : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// v7 캘린더의 삭제 버튼과 같은 빨강·연분홍.
const Color _accentRed = Color(0xFFE62B34);
const Color _dangerSoft = Color(0xFFFDECEC);
