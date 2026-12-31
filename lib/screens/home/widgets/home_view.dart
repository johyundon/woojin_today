import 'dart:math';

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'campus_scene.dart';
import 'class_text.dart';
import 'home_top_icon_button.dart';

/// 홈에 보여 줄 말. 지금 가장 필요한 것 하나만 담는다.
class HomeMessage {
  const HomeMessage({
    required this.title,
    required this.action,
    required this.onAction,
    this.onTap,
    this.detail,
    this.place,
  });

  /// 크게 두 줄로 적는 말.
  final (String, String) title;
  final String? detail;

  /// 강의동 위에 띄울 강의실. 누르면 [onAction]과 같다.
  final String? place;

  /// 우진이가 하는 말이자 누를 버튼.
  final String action;
  final VoidCallback onAction;

  /// 큰 글을 눌렀을 때.
  final VoidCallback? onTap;
}

/// 홈 화면. 하늘 위에 [message]를 적고 아래에 캠퍼스 그림을 그린다. [due]는 곧
/// 챙길 일정 한 줄이다.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.now,
    required this.message,
    required this.onNoticeTap,
    required this.hasNewNotice,
    this.due,
    this.onDueTap,
  });

  final DateTime now;
  final HomeMessage message;
  final VoidCallback onNoticeTap;
  final bool hasNewNotice;
  final String? due;
  final VoidCallback? onDueTap;

  /// 작은 휴대폰에서도 그림은 이 높이까지만 줄이고, 모자라면 화면을 민다.
  static const double _minScene = CampusScene.height * 0.62;

  @override
  Widget build(BuildContext context) {
    final tone = CampusSceneTone.at(now);
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: tone.sky,
          stops: const [0, 0.32, 0.52, 0.8],
        ),
      ),
      child: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(26, top + 4, 14, 8),
              child: _words(tone),
            ),
          ),
          SliverLayoutBuilder(
            builder: (context, box) => SliverToBoxAdapter(
              child: SizedBox(
                height: max(
                  _minScene,
                  box.viewportMainAxisExtent - box.precedingScrollExtent,
                ),
                child: CampusScene(
                  tone: tone,
                  place: switch (message.place) {
                    final place? => _Bubble(
                      place,
                      color: Colors.white,
                      ink: tone.ground,
                      onTap: message.onAction,
                    ),
                    null => null,
                  },
                  action: _Bubble(
                    message.action,
                    color: tone.accent,
                    ink: tone.ground,
                    arrow: true,
                    onTap: message.onAction,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _words(CampusSceneTone tone) {
    final (first, second) = message.title;
    // 과목 이름이 길면 작게 적고 두 줄까지 접는다. 보통은 한 줄에 맞춘다.
    final long = first.length > 10;
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WordText(
          first,
          maxLines: long ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: long ? _titleStyle.copyWith(fontSize: 33) : _titleStyle,
        ),
        WordText(
          second,
          maxLines: long ? 2 : 1,
          style: long ? _titleStyle.copyWith(fontSize: 33) : _titleStyle,
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${now.month}월 ${now.day}일 '
                '${weekdayLabelsMonFirst[now.weekday - 1]}요일',
                style: _smallStyle.copyWith(fontSize: 17),
              ),
            ),
            HomeV7IconButton(
              icon: HomeV7IconButton.notificationsIcon,
              semanticLabel: '알림',
              color: Colors.white,
              onTap: onNoticeTap,
              dot: hasNewNotice,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Pressable(
                onTap: message.onTap ?? message.onAction,
                pressedScale: 0.98,
                child: Container(
                  width: double.infinity,
                  color: Colors.transparent,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (long)
                        title
                      else
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: title,
                        ),
                      if (message.detail case final detail?) ...[
                        const SizedBox(height: 10),
                        WordText(detail, style: _smallStyle),
                      ],
                    ],
                  ),
                ),
              ),
              if (due case final due?)
                Pressable(
                  onTap: onDueTap ?? message.onAction,
                  pressedScale: 0.98,
                  child: Container(
                    color: Colors.transparent,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: WordText(due, style: _smallStyle),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 그림 위의 말풍선 버튼.
class _Bubble extends StatelessWidget {
  const _Bubble(
    this.text, {
    required this.color,
    required this.ink,
    required this.onTap,
    this.arrow = false,
  });

  final String text;
  final Color color;
  final Color ink;
  final VoidCallback onTap;

  /// 왼쪽 우진이가 하는 말이면 true. 꼬리 쪽 모서리를 세우고 화살표를 붙인다.
  final bool arrow;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: EdgeInsets.fromLTRB(16, 10, arrow ? 10 : 16, 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22)
              .copyWith(bottomLeft: arrow ? const Radius.circular(5) : null),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: WordText(
                text,
                style: TextStyle(
                  color: ink,
                  fontSize: 16,
                  height: 1.35,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (arrow) Icon(Icons.chevron_right_rounded, size: 22, color: ink),
          ],
        ),
      ),
    ),
  );
}

/// 앞 수업 건물에서 다음 수업 건물까지 걷는 길을 찾아 [builder]에 넘긴다. 아직
/// 못 찾았거나 두 건물을 모르면 null.
class WalkMinutes extends StatefulWidget {
  const WalkMinutes({
    super.key,
    required this.origin,
    required this.destination,
    required this.builder,
  });

  final CampusBuilding? origin;
  final CampusBuilding? destination;
  final Widget Function(BuildContext context, int? minutes) builder;

  @override
  State<WalkMinutes> createState() => _WalkMinutesState();
}

class _WalkMinutesState extends State<WalkMinutes> {
  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WalkMinutes old) {
    super.didUpdateWidget(old);
    if (old.origin?.name != widget.origin?.name ||
        old.destination?.name != widget.destination?.name) {
      _route = null;
      _load();
    }
  }

  Future<void> _load() async {
    final origin = widget.origin;
    final destination = widget.destination;
    final route = await campusRouteBetween(origin, destination);
    if (!mounted ||
        route == null ||
        widget.origin?.name != origin?.name ||
        widget.destination?.name != destination?.name) {
      return;
    }
    setState(() => _route = route);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _route?.walkMinutes);
}

/// 지금 듣고 있거나 다음에 들을 수업을 알리는 말. [walk]는 앞 수업 건물에서 걷는 분.
HomeMessage classMessage({
  required TodayClass item,
  required String room,
  required int nowMinutes,
  required CampusBuilding? building,
  required int? walk,
  required bool seasonal,
  required VoidCallback onTap,
  required VoidCallback onDirections,
}) {
  final slot = item.slot;
  final left = slot.startMinutes - nowMinutes;
  final inClass = left <= 0;
  // 한참 남았으면 언제 나갈지 아직 알 필요가 없다.
  final soon = walk != null && left > 0 && left <= 120;
  final detail = inClass
      ? '${durationLabel(slot.endMinutes - nowMinutes)} 뒤에 끝나요'
      : soon
      ? left > walk
            ? '${clockLabel(slot.startMinutes - walk)}에 나가면 딱 맞아요'
            : '지금 나가야 해요'
      : '${clockLabel(slot.startMinutes)}에 시작해요';
  return HomeMessage(
    title: (
      item.course.courseName,
      inClass ? '지금 수업 중' : '${durationLabel(left)} 뒤 시작',
    ),
    detail: seasonal ? '계절학기, $detail' : detail,
    place: placeLabel(room, building),
    action: soon ? '걸어서 $walk분, 길찾기' : '길찾기',
    onTap: onTap,
    onAction: onDirections,
  );
}

const TextStyle _titleStyle = TextStyle(
  fontFamily: 'Gothic A1',
  color: Colors.white,
  fontSize: 46,
  height: 1.22,
  letterSpacing: -2.4,
  fontWeight: FontWeight.w300,
);
const TextStyle _smallStyle = TextStyle(
  color: Colors.white,
  fontSize: 18,
  height: 1.4,
  letterSpacing: -0.4,
  fontWeight: FontWeight.w600,
);
