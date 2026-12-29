import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../campus_map_colors.dart';
import '../models/campus_rooms.dart';

/// 지도에서 건물을 고르면 아래에서 올라오는 시트(시안 "해당 건물 선택 시")
/// — 건물 이름, 닫기(X), (있으면) 층별 강의실 목록, "출발지" · "도착지" 버튼.
///
/// 강의실이 있으면 시간표 시트처럼 위쪽(손잡이·이름)을 끌어 높이를 바꾼다
/// (화면의 25%·50%·90%에 멈춤, 처음 50%). 25%에선 이름·버튼만 남는다.
class BuildingEndpointSheet extends StatefulWidget {
  const BuildingEndpointSheet({
    super.key,
    required this.buildingName,
    required this.onClose,
    required this.onSetOrigin,
    required this.onSetDestination,
    this.rooms = const [],
    this.highlightedRoomCodes = const {},
  });

  final String buildingName;

  /// 눈에 띄게 할 강의실 번호. 시간표의 "강의실 위치 보기"로 들어왔을 때만
  /// 그 과목 강의실이 들어 있고, 다른 길로 열면 비어 있다(2026-12-10 요청).
  final Set<String> highlightedRoomCodes;

  /// 이 건물의 강의실. 비어 있으면 목록 칸을 숨긴다.
  final List<CampusRoom> rooms;
  final VoidCallback onClose;

  /// "출발지" — 이 건물을 출발지로.
  final VoidCallback onSetOrigin;

  /// "도착지" — 이 건물을 도착지로.
  final VoidCallback onSetDestination;

  /// 시트가 멈추는 높이(화면 높이 비율, 낮은 것부터). 동료 피드백(2026-12-09).
  static const List<double> sheetStops = [0.25, 0.5, 0.9];

  @override
  State<BuildingEndpointSheet> createState() => _BuildingEndpointSheetState();
}

class _BuildingEndpointSheetState extends State<BuildingEndpointSheet> {
  static const double _startFraction = 0.5;
  double _fraction = _startFraction;

  @override
  void didUpdateWidget(BuildingEndpointSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 다른 건물을 고르면 처음 높이로 다시 연다.
    if (oldWidget.buildingName != widget.buildingName) {
      _fraction = _startFraction;
    }
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final h = MediaQuery.sizeOf(context).height;
    final stops = BuildingEndpointSheet.sheetStops;
    setState(() {
      _fraction = (_fraction - details.delta.dy / h).clamp(
        stops.first,
        stops.last,
      );
    });
  }

  void _onDragEnd(DragEndDetails details) {
    setState(() {
      _fraction = snapSheetFraction(
        BuildingEndpointSheet.sheetStops,
        _fraction,
        details.velocity.pixelsPerSecond.dy,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rooms = widget.rooms;
    final draggable = rooms.isNotEmpty;
    return _CampusBottomSheet(
      title: widget.buildingName,
      subtitle: rooms.isEmpty ? null : '강의실 ${rooms.length}개',
      onClose: widget.onClose,
      body: rooms.isEmpty
          ? null
          : _RoomList(
              rooms: rooms,
              highlightedCodes: widget.highlightedRoomCodes,
            ),
      heightFraction: draggable ? _fraction : null,
      onDragUpdate: draggable ? _onDragUpdate : null,
      onDragEnd: draggable ? _onDragEnd : null,
      buttons: [
        _SheetButton(
          label: '출발지',
          background: AppColors.greenSoft,
          foreground: AppColors.green,
          onTap: widget.onSetOrigin,
        ),
        _SheetButton(
          label: '도착지',
          background: AppColors.green,
          foreground: Colors.white,
          onTap: widget.onSetDestination,
        ),
      ],
    );
  }
}

/// 손을 뗀 시트 높이를 [stops] 중 하나에 붙인다. 가장 가까운 높이로 가고,
/// 빠르게 튕기면(초당 300 넘게, [velocity]는 아래가 +) 그 방향의 다음 높이로.
double snapSheetFraction(List<double> stops, double current, double velocity) {
  if (velocity < -300) {
    return stops.firstWhere(
      (s) => s > current + 0.01,
      orElse: () => stops.last,
    );
  }
  if (velocity > 300) {
    return stops.lastWhere(
      (s) => s < current - 0.01,
      orElse: () => stops.first,
    );
  }
  return stops.reduce(
    (a, b) => (a - current).abs() <= (b - current).abs() ? a : b,
  );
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
            background: show == null ? AppColors.fillDisabled : AppColors.green,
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
    this.heightFraction,
    this.onDragUpdate,
    this.onDragEnd,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final List<Widget> buttons;

  /// 제목 아래, 버튼 위에 넣을 내용(강의실 목록 등).
  final Widget? body;

  /// 시트 높이(화면 높이 비율). null이면 내용 높이대로. 주면 [body]가 남는
  /// 칸을 채우고, 칸이 너무 좁으면 [body]를 숨긴다.
  final double? heightFraction;

  /// 위쪽(손잡이·제목)을 위아래로 끌 때.
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  /// 목록 없이 손잡이·제목·회색 줄·버튼만 들어가는 높이(아래 여백 빼고).
  static const double _collapsedHeight = 176;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomPadding = bottomInset > 16 ? bottomInset : 16.0;
    final subtitle = this.subtitle;
    final fraction = heightFraction;
    final body = this.body;
    final header = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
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
                    fontWeight: FontWeight.w600,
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
        ],
      ),
    );
    final Widget? bodySlot = body == null
        ? null
        : fraction == null
        ? body
        // 높이가 정해진 시트: 목록이 남는 칸을 채우고, 너무 좁으면(25%) 숨긴다.
        : Expanded(
            child: LayoutBuilder(
              builder: (context, box) => box.maxHeight < 48
                  ? const SizedBox.shrink()
                  : SizedBox(height: box.maxHeight, child: body),
            ),
          );
    return Container(
      height: fraction == null
          ? null
          : math.max(
              MediaQuery.sizeOf(context).height * fraction,
              _collapsedHeight + extraTextHeight(context, 17) + bottomPadding,
            ),
      padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
      decoration: const BoxDecoration(
        color: CampusMapColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: CampusMapColors.sheetShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          if (bodySlot != null) ...[const SizedBox(height: 12), bodySlot],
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
/// 시트 높이가 정한 칸 안에서 스크롤한다. [highlightedCodes]에 든 강의실은
/// 층 목록에서 빼서 맨 위 "찾는 강의실" 칸에 초록 바탕으로 따로 보여 준다
/// (사용자 결정, 2026-12-10).
class _RoomList extends StatelessWidget {
  const _RoomList({required this.rooms, this.highlightedCodes = const {}});

  final List<CampusRoom> rooms;
  final Set<String> highlightedCodes;

  static String _floorLabel(int? floor) => switch (floor) {
    null => '기타',
    0 => '지하',
    _ => '$floor층',
  };

  static Widget _sectionTitle(String text, {Color color = AppColors.textSub}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final found = [
      for (final room in rooms)
        if (highlightedCodes.contains(room.code)) room,
    ];
    final byFloor = <int?, List<CampusRoom>>{};
    for (final room in rooms) {
      if (highlightedCodes.contains(room.code)) continue;
      byFloor.putIfAbsent(room.floor, () => []).add(room);
    }
    final floors = byFloor.keys.toList()
      ..sort((a, b) => (a ?? 99).compareTo(b ?? 99));
    return Container(
      key: const ValueKey('building-room-list'),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListView(
        // 줄마다 좌우 8을 두어(찾는 강의실 바탕이 들어갈 자리) 글자 위치는
        // 예전 14 그대로다.
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
        children: [
          if (found.isNotEmpty) ...[
            _sectionTitle('찾는 강의실', color: AppColors.green),
            for (final room in found)
              _HighlightedRoomRow(
                key: ValueKey('highlighted-room-${room.code}'),
                room: room,
                floorLabel: _floorLabel(room.floor),
              ),
          ],
          for (final floor in floors) ...[
            _sectionTitle(_floorLabel(floor)),
            for (final room in byFloor[floor]!)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: _RoomRowText(room: room, highlighted: false),
              ),
          ],
        ],
      ),
    );
  }
}

/// 찾는 강의실 줄 — 초록 바탕, 초록 굵은 글씨, 오른쪽에 몇 층인지.
class _HighlightedRoomRow extends StatelessWidget {
  const _HighlightedRoomRow({
    super.key,
    required this.room,
    required this.floorLabel,
  });

  final CampusRoom room;
  final String floorLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.greenSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.greenSoftLine),
      ),
      child: Row(
        children: [
          Expanded(child: _RoomRowText(room: room, highlighted: true)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              floorLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 강의실 줄의 "번호 · 이름" 글자.
class _RoomRowText extends StatelessWidget {
  const _RoomRowText({required this.room, required this.highlighted});

  final CampusRoom room;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            room.code,
            style: TextStyle(
              color: highlighted ? AppColors.green : AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
        ),
        Expanded(
          child: Text(
            room.name,
            style: TextStyle(
              color: highlighted ? AppColors.greenText : AppColors.textBody,
              fontSize: 15,
              fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}
