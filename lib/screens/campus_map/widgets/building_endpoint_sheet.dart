import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../widgets/pressable.dart';
import '../campus_map_colors.dart';
import '../models/campus_rooms.dart';

/// 지도에서 건물을 고르면 아래에서 올라오는 시트(시안 "해당 건물 선택 시")
/// — 건물 이름, 닫기(X), (있으면) 층별 강의실 목록, "출발지" · "도착지" 버튼.
class BuildingEndpointSheet extends StatelessWidget {
  const BuildingEndpointSheet({
    super.key,
    required this.buildingName,
    required this.onClose,
    required this.onSetOrigin,
    required this.onSetDestination,
    this.rooms = const [],
  });

  final String buildingName;

  /// 이 건물의 강의실. 비어 있으면 목록 칸을 숨긴다.
  final List<CampusRoom> rooms;
  final VoidCallback onClose;

  /// "출발지" — 이 건물을 출발지로.
  final VoidCallback onSetOrigin;

  /// "도착지" — 이 건물을 도착지로.
  final VoidCallback onSetDestination;

  @override
  Widget build(BuildContext context) {
    return _CampusBottomSheet(
      title: buildingName,
      subtitle: rooms.isEmpty ? null : '강의실 ${rooms.length}개',
      onClose: onClose,
      body: rooms.isEmpty ? null : _RoomList(rooms: rooms),
      buttons: [
        _SheetButton(
          label: '출발지',
          background: AppColors.blueSoft,
          foreground: AppColors.blue,
          onTap: onSetOrigin,
        ),
        _SheetButton(
          label: '도착지',
          background: AppColors.blue,
          foreground: Colors.white,
          onTap: onSetDestination,
        ),
      ],
    );
  }
}

/// 길안내 화면 아래 시트 — 도착(없으면 출발) 이름과 회색 한 줄([subtitle]).
/// 길을 아직 안 그렸으면 "경로 보기" 버튼을 보여 준다. 출발지·도착지가
/// 다 정해지기 전엔 회색으로 눌리지 않는다. 길을 그린 뒤엔 버튼이 없다.
class RouteSummarySheet extends StatelessWidget {
  const RouteSummarySheet({
    super.key,
    required this.title,
    required this.onClose,
    required this.showButton,
    required this.onShowRoute,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;

  /// "경로 보기" 버튼을 보여 줄지(길을 그린 뒤엔 false).
  final bool showButton;

  /// null이면 "경로 보기"를 회색으로 막는다(출발지·도착지가 다 없을 때).
  final VoidCallback? onShowRoute;

  @override
  Widget build(BuildContext context) {
    final show = onShowRoute;
    return _CampusBottomSheet(
      title: title,
      subtitle: subtitle,
      onClose: onClose,
      buttons: [
        if (showButton)
          _SheetButton(
            label: '경로 보기',
            background: show == null ? AppColors.fillDisabled : AppColors.blue,
            foreground: show == null ? AppColors.textMuted : Colors.white,
            onTap: show,
          ),
      ],
    );
  }
}

/// 화면 아래 끝까지 붙는 흰 시트 틀 — 손잡이, 제목 + X, (있으면) 회색 한 줄,
/// 버튼들(같은 너비로 나란히, 없으면 생략). 홈 바(아래 안전 영역)만큼 아래 여백을 준다.
class _CampusBottomSheet extends StatelessWidget {
  const _CampusBottomSheet({
    required this.title,
    required this.onClose,
    required this.buttons,
    this.subtitle,
    this.body,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final List<Widget> buttons;

  /// 제목 아래, 버튼 위에 넣을 내용(강의실 목록 등).
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final subtitle = this.subtitle;
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        bottomInset > 16 ? bottomInset : 16,
      ),
      decoration: const BoxDecoration(
        color: CampusMapColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: CampusMapColors.sheetShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.fillDisabled,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: CampusMapColors.buildingName,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              Pressable.icon(
                onTap: onClose,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                      size: 24,
                      semanticLabel: '닫기',
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.2,
              ),
            ),
          ],
          if (body case final body?) ...[const SizedBox(height: 12), body],
          if (buttons.isNotEmpty) ...[
            SizedBox(height: body == null ? 24 : 16),
            Row(
              children: [
                for (var i = 0; i < buttons.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: buttons[i]),
                ],
              ],
            ),
          ] else
            const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final Color background;
  final Color foreground;

  /// null이면 눌러도 아무 일 없다(회색 버튼).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) return box;
    return Pressable(onTap: tap, child: box);
  }
}

/// 건물 시트의 강의실 목록 — 층마다 "N층" 제목 아래 "번호 · 이름" 줄.
/// 강의실이 많은 건물에서도 시트가 화면을 다 덮지 않게 높이를 화면의
/// 35%로 묶고 그 안에서만 스크롤한다.
class _RoomList extends StatelessWidget {
  const _RoomList({required this.rooms});

  final List<CampusRoom> rooms;

  static String _floorLabel(int? floor) => switch (floor) {
    null => '기타',
    0 => '지하',
    _ => '$floor층',
  };

  @override
  Widget build(BuildContext context) {
    final byFloor = <int?, List<CampusRoom>>{};
    for (final room in rooms) {
      byFloor.putIfAbsent(room.floor, () => []).add(room);
    }
    final floors = byFloor.keys.toList()
      ..sort((a, b) => (a ?? 99).compareTo(b ?? 99));
    final maxHeight = MediaQuery.sizeOf(context).height * 0.35;
    return Container(
      key: const ValueKey('building-room-list'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
        children: [
          for (final floor in floors) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 4),
              child: Text(
                _floorLabel(floor),
                style: const TextStyle(
                  color: AppColors.textSub,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final room in byFloor[floor]!)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        room.code,
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        room.name,
                        style: const TextStyle(
                          color: AppColors.textBody,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
