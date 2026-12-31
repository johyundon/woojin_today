import 'dart:math';

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../utils/weekday_labels.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'class_text.dart';
import 'home_object.dart';
import 'home_top_icon_button.dart';

/// 홈의 큰 칸. 지금 가장 필요한 것 하나를 알려 준다.
class HomeHero {
  const HomeHero({
    required this.title,
    required this.object,
    required this.onTap,
    this.label,
    this.detail,
    this.action,
    this.onAction,
  });

  /// 제목 위의 작은 글("20분 뒤 시작").
  final String? label;
  final String title;
  final String? detail;
  final HomeObject object;
  final VoidCallback onTap;

  /// 왼쪽 아래 버튼. 없으면 버튼을 그리지 않는다.
  final String? action;
  final VoidCallback? onAction;
}

/// 홈 아래쪽의 작은 칸(학식, 챙길 일정).
class HomeTile {
  const HomeTile({
    required this.label,
    required this.title,
    required this.object,
    required this.onTap,
    this.more = 0,
  });

  final String label;
  final String title;
  final HomeObject object;
  final VoidCallback onTap;

  /// 여기에 다 못 적은 일정의 수.
  final int more;
}

/// 홈 화면. 이번 주 날짜 아래에 큰 칸 하나와 작은 칸 두 개를 놓는다.
class HomeView extends StatelessWidget {
  const HomeView({
    super.key,
    required this.now,
    required this.hero,
    required this.tiles,
    required this.onDateTap,
    required this.onNoticeTap,
    required this.hasNewNotice,
  });

  final DateTime now;
  final HomeHero hero;
  final (HomeTile, HomeTile) tiles;
  final VoidCallback onDateTap;
  final VoidCallback onNoticeTap;
  final bool hasNewNotice;

  /// 넓은 화면에서 칸이 너무 넓어지지 않게 하는 폭.
  static const double _maxWidth = 560;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return DefaultTextStyle.merge(
      style: const TextStyle(fontFamily: 'Pretendard'),
      child: Column(
        children: [
          SizedBox(height: top + 6),
          _centered(_header()),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = min(box.maxWidth, _maxWidth) - 32;
                // 남는 높이를 두 줄이 나눠 갖고, 모자라면 화면을 민다.
                final height = max(0.0, box.maxHeight - 18 - _gap - 14);
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.only(top: 18, bottom: 14),
                  child: _centered(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          _Hero(
                            hero,
                            width: width,
                            minHeight: (height * 0.588).clamp(236, 380),
                          ),
                          const SizedBox(height: _gap),
                          _tiles(
                            (width - _gap) / 2,
                            (height * 0.412).clamp(184, 266),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _centered(Widget child) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: child,
    ),
  );

  Widget _tiles(double width, double minHeight) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, tile) in [tiles.$1, tiles.$2].indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(
            child: _Tile(
              tile,
              width: width,
              minHeight: minHeight,
              vivid: i > 0,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _header() => Column(
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 26, right: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${now.month}월',
                style: const TextStyle(
                  color: homeInk,
                  fontSize: 22,
                  height: 1.3,
                  letterSpacing: -0.66,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            HomeV7IconButton(
              icon: HomeV7IconButton.notificationsIcon,
              semanticLabel: '알림',
              color: homeInk,
              onTap: onNoticeTap,
              dot: hasNewNotice,
            ),
          ],
        ),
      ),
      Semantics(
        button: true,
        label:
            '${now.month}월 ${now.day}일 '
            '${weekdayLabelsMonFirst[now.weekday - 1]}요일, 일정 보기',
        excludeSemantics: true,
        child: Pressable(
          onTap: onDateTap,
          pressedScale: 0.98,
          child: Container(
            color: Colors.transparent,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Row(
              children: [
                for (var i = 1; i <= 7; i++)
                  Expanded(
                    child: _Day(
                      DateTime(now.year, now.month, now.day - now.weekday + i),
                      today: i == now.weekday,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

/// 이번 주의 하루. 오늘은 검은 동그라미로 채운다.
class _Day extends StatelessWidget {
  const _Day(this.date, {required this.today});

  final DateTime date;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final weekend = date.weekday > DateTime.friday;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        children: [
          Text(
            weekdayLabelsMonFirst[date.weekday - 1],
            style: const TextStyle(
              color: _gray,
              fontSize: 12.5,
              height: 1.2,
              letterSpacing: -0.25,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: today ? homeInk : null,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${date.day}',
              softWrap: false,
              style: TextStyle(
                color: today
                    ? Colors.white
                    : weekend
                    ? const Color(0xFF8E8F98)
                    : homeInk,
                fontSize: 17,
                height: 1.2,
                letterSpacing: -0.34,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.hero, {required this.width, required this.minHeight});

  final HomeHero hero;
  final double width;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final long = hero.title.length > 11;
    final object = min(min(204.0, width * 0.55), minHeight * 0.62);
    return Semantics(
      button: true,
      child: Pressable(
        onTap: hero.onTap,
        pressedScale: 0.98,
        child: Container(
          width: width,
          constraints: BoxConstraints(minHeight: minHeight),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: _yellow,
            gradient: const RadialGradient(
              center: Alignment(0.76, 0.56),
              radius: 1,
              colors: [Color(0xFFFFE566), _yellow],
              stops: [0, 0.75],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: hero.object == HomeObject.school ? 6 : 12,
                bottom: hero.object == HomeObject.school ? -3 : 6,
                child: HomeObjectImage(hero.object, size: object),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hero.label case final label?)
                            WordText(label, style: _heroLabel),
                          const SizedBox(height: 2),
                          WordText(
                            hero.title,
                            style: long
                                ? _heroTitle.copyWith(
                                    fontSize: 26,
                                    letterSpacing: -1,
                                  )
                                : _heroTitle,
                          ),
                          if (hero.detail case final detail?) ...[
                            const SizedBox(height: 4),
                            WordText(detail, style: _heroDetail),
                          ],
                        ],
                      ),
                      // 버튼이 없으면 글이 그림에 닿지 않게 자리만 비운다.
                      SizedBox(height: hero.action == null ? object * 0.8 : 20),
                      if (hero.action case final action?)
                        _HeroButton(action, onTap: hero.onAction ?? hero.onTap),
                    ],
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

class _HeroButton extends StatelessWidget {
  const _HeroButton(this.text, {required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.fromLTRB(17, 10, 21, 10),
        decoration: BoxDecoration(
          color: homeInk,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.near_me_rounded, size: 21, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  height: 1.3,
                  letterSpacing: -0.33,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(
    this.tile, {
    required this.width,
    required this.minHeight,
    required this.vivid,
  });

  final HomeTile tile;
  final double width;
  final double minHeight;

  /// 오른쪽의 짙은 보랏빛 파랑 칸인지. 왼쪽은 밝은 회색이다.
  final bool vivid;

  @override
  Widget build(BuildContext context) {
    final ink = vivid ? Colors.white : homeInk;
    final soft = vivid ? const Color(0xFFD9D6FF) : const Color(0xFF62636B);
    // 제목이 길면 조금 작게 적고 그림 자리를 내준다.
    final long = tile.title.length > 14;
    // "외 2개"가 있으면 그 옆에 들어갈 만큼만 그리고, 자리가 없으면 그리지 않는다.
    final room = tile.more > 0
        ? width - 36 - MediaQuery.textScalerOf(context).scale(48)
        : width * 0.74;
    final object = min(long ? 88.0 : 128.0, room);
    final title = WordText(
      tile.title,
      style: _tileTitle.copyWith(color: ink, fontSize: long ? 17 : null),
    );
    return Semantics(
      button: true,
      child: Pressable(
        onTap: tile.onTap,
        pressedScale: 0.97,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: vivid ? null : const Color(0xFFF0F1F5),
            gradient: vivid
                ? const LinearGradient(
                    begin: Alignment(-0.5, -1),
                    end: Alignment(0.5, 1),
                    colors: [Color(0xFF4A3BFF), Color(0xFF2A1FC9)],
                  )
                : null,
          ),
          child: Stack(
            children: [
              if (object >= 48)
                Positioned(
                  right: 10,
                  bottom: 8,
                  child: HomeObjectImage(tile.object, size: object),
                ),
              if (tile.more > 0)
                Positioned(
                  left: 20,
                  bottom: 18,
                  child: Text(
                    '외 ${tile.more}개',
                    style: _tileLabel.copyWith(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  14,
                  max(48, object * 0.82),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WordText(
                      tile.label,
                      style: _tileLabel.copyWith(color: soft),
                    ),
                    const SizedBox(height: 3),
                    // 띄어쓰기가 없는 짧은 말은 줄을 바꾸지 않고 줄여서 맞춘다.
                    if (long || tile.title.contains(' '))
                      title
                    else
                      FittedBox(fit: BoxFit.scaleDown, child: title),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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

/// 지금 듣고 있거나 다음에 들을 수업을 알리는 큰 칸. [walk]는 앞 수업 건물에서 걷는
/// 분.
HomeHero classHero({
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
  final when = inClass
      ? '지금 수업 중, ${durationLabel(slot.endMinutes - nowMinutes)} 남음'
      : '${durationLabel(left)} 뒤 시작';
  final name = item.course.courseName;
  final what = inClass ? name : '${clockLabel(slot.startMinutes)} $name';
  // "공다A 414호, 공대 다동"은 건물 이름을 아래 줄로 내린다.
  final place = placeLabel(room, building)?.split(', ');
  return HomeHero(
    label: seasonal ? '계절학기, $when' : when,
    title: place?.first ?? name,
    detail: place == null
        ? inClass
              ? null
              : '${clockLabel(slot.startMinutes)} 시작'
        : [...place.skip(1), what].join(', '),
    object: HomeObject.school,
    onTap: onTap,
    // 한참 남았거나 이미 수업 중이면 걷는 시간은 아직 필요 없다.
    action: walk != null && left > 0 && left <= 120 ? '걸어서 $walk분' : '길찾기',
    onAction: onDirections,
  );
}

const Color homeInk = Color(0xFF17150C);
const Color _yellow = Color(0xFFFFCD0A);
const Color _gray = Color(0xFF74757E);

const TextStyle _heroLabel = TextStyle(
  color: homeInk,
  fontSize: 17,
  height: 1.3,
  letterSpacing: -0.34,
  fontWeight: FontWeight.w600,
);
const TextStyle _heroTitle = TextStyle(
  color: homeInk,
  fontSize: 33,
  height: 1.24,
  letterSpacing: -1.2,
  fontWeight: FontWeight.w700,
);
const TextStyle _heroDetail = TextStyle(
  color: Color(0xFF5E4A00),
  fontSize: 16.5,
  height: 1.35,
  letterSpacing: -0.33,
  fontWeight: FontWeight.w500,
);
const TextStyle _tileLabel = TextStyle(
  fontSize: 14.5,
  height: 1.25,
  letterSpacing: -0.29,
  fontWeight: FontWeight.w500,
);
const TextStyle _tileTitle = TextStyle(
  fontSize: 20,
  height: 1.28,
  letterSpacing: -0.5,
  fontWeight: FontWeight.w700,
);
