import 'dart:math';

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/time_format.dart';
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
    this.actionIcon = Icons.near_me_rounded,
    this.count,
    this.period,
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
  final IconData actionIcon;

  /// 있으면 [title] 대신 숫자를 아주 크게 적는다("59일"). [title]은 읽어 주는 말.
  final (int, String)? count;

  /// 있으면 아래에 얼마나 지났는지 막대로 그린다.
  final HeroPeriod? period;
}

/// 큰 칸 아래 막대의 지나온 비율(0~1)과 양 끝 날짜.
typedef HeroPeriod = ({double passed, String start, String end});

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
    this.banner,
  });

  final DateTime now;
  final HomeHero hero;
  final (HomeTile, HomeTile) tiles;
  final VoidCallback onDateTap;
  final VoidCallback onNoticeTap;
  final bool hasNewNotice;

  /// 날짜 아래의 공지 칸.
  final Widget? banner;

  /// 넓은 화면에서 칸이 너무 넓어지지 않게 하는 폭.
  static const double _maxWidth = 560;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Column(
      children: [
        SizedBox(height: top + 6),
        _centered(_header()),
        if (banner case final banner?) _centered(banner),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = min(box.maxWidth, _maxWidth) - 32;
              // 남는 높이를 두 줄이 나눠 갖고, 모자라면 화면을 민다.
              final height = max(0.0, box.maxHeight - _gap * 2 - 14);
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.only(top: _gap, bottom: 14),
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
    // 글자를 키우면 글이 아래로 길어져 그림을 줄인다.
    final scaler = MediaQuery.textScalerOf(context);
    final scale = max(1.0, scaler.scale(10) / 10);
    // 왼쪽 버튼이나 큰 숫자 옆에 남는 폭 안에서 그린다.
    final beside = switch (hero) {
      HomeHero(:final action?) =>
        width - 24 - _HeroButton.widthOf(action, scaler) - 20,
      HomeHero(count: _?) => width - 24 - 150 * min(scale, 1.1) - 12,
      _ => width,
    };
    final object = max(
      84.0,
      min(min(min(204.0, width * 0.55), minHeight * 0.62) / scale, beside),
    );
    final period = hero.period;
    // 막대가 있으면 그림이 막대를 가리지 않게 그 위에 세운다.
    final floor = period == null ? null : _periodHeight(context) + 20;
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
            gradient: UiColors.yellowGradient,
          ),
          child: Stack(
            children: [
              Positioned(
                right: hero.object == HomeObject.school ? 6 : 12,
                bottom: floor ?? (hero.object == HomeObject.school ? -3 : 6),
                child: HomeObjectImage(hero.object, size: object),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    24,
                    period == null ? 20 : 24,
                    20,
                  ),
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
                          SizedBox(height: hero.count == null ? 2 : 12),
                          if (hero.count case final count?)
                            _Count(count, label: hero.title)
                          else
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
                            // 숫자 칸은 그림이 바로 옆까지 올라와 글 폭을 줄인다.
                            SizedBox(
                              width: hero.count == null
                                  ? null
                                  : max(96, width - object - 40),
                              child: WordText(
                                detail,
                                style: _heroDetail,
                                maxLines: hero.count == null ? null : 3,
                              ),
                            ),
                          ],
                        ],
                      ),
                      // 버튼이 없으면 글이 그림에 닿지 않게 자리만 비운다.
                      SizedBox(
                        height: hero.action != null || hero.count != null
                            ? 20
                            : object * 0.8,
                      ),
                      if (period != null) _Period(period),
                      if (hero.action case final action?)
                        _HeroButton(
                          action,
                          icon: hero.actionIcon,
                          onTap: hero.onAction ?? hero.onTap,
                        ),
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

/// "59일"처럼 남은 날을 아주 크게 적은 숫자. [label]은 화면 읽기용 문장.
class _Count extends StatelessWidget {
  const _Count(this.count, {required this.label});

  final (int, String) count;
  final String label;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.1,
    child: Text.rich(
      TextSpan(
        text: '${count.$1}',
        children: [
          TextSpan(
            text: count.$2,
            style: const TextStyle(fontSize: 33, letterSpacing: -1),
          ),
        ],
      ),
      semanticsLabel: label,
      softWrap: false,
      style: const TextStyle(
        color: homeInk,
        fontSize: 92,
        height: 1,
        letterSpacing: -5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// 큰 칸 아래의 기간 막대와 양 끝 날짜.
class _Period extends StatelessWidget {
  const _Period(this.period);

  final HeroPeriod period;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        height: _barHeight,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: const Color(0x2617150C),
          borderRadius: BorderRadius.circular(_barHeight / 2),
        ),
        child: FractionallySizedBox(
          widthFactor: period.passed.clamp(0.04, 1),
          child: Container(
            decoration: BoxDecoration(
              color: homeInk,
              borderRadius: BorderRadius.circular(_barHeight / 2),
            ),
          ),
        ),
      ),
      const SizedBox(height: _barGap),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(period.start, style: _periodText),
          Text(period.end, style: _periodText),
        ],
      ),
    ],
  );
}

const double _barHeight = 10;
const double _barGap = 8;

double _periodHeight(BuildContext context) =>
    _barHeight +
    _barGap +
    MediaQuery.textScalerOf(context).scale(_periodText.fontSize!) *
        _periodText.height!;

class _HeroButton extends StatelessWidget {
  const _HeroButton(this.text, {required this.icon, required this.onTap});

  final String text;
  final IconData icon;
  final VoidCallback onTap;

  static const TextStyle _style = TextStyle(
    color: Colors.white,
    fontSize: 16.5,
    height: 1.3,
    letterSpacing: -0.33,
    fontWeight: FontWeight.w600,
  );

  /// 버튼이 차지할 폭. 옆에 놓을 그림의 크기를 정할 때 쓴다.
  static double widthOf(String text, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: _style.copyWith(fontFamily: 'Pretendard'),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = painter.width + 17 + 21 + 27;
    painter.dispose();
    return width;
  }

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
            Icon(icon, size: 21, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(child: Text(text, style: _style)),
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
    // 9자가 넘으면 두 줄이 될 수 있어 그림을 줄여 글과 겹치지 않게 한다.
    final object = min(
      long ? 88.0 : (tile.title.length > 9 ? 96.0 : 128.0),
      room,
    );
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
            color: vivid ? null : UiColors.card,
            gradient: vivid ? UiColors.indigoGradient : null,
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
                    '${tile.more}개 더',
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
  bool freePeriod = false,
  bool first = false,
  required VoidCallback onTap,
  required VoidCallback onDirections,
}) {
  final slot = item.slot;
  final left = slot.startMinutes - nowMinutes;
  final inClass = left <= 0;
  final name = item.course.courseName;
  if (inClass) {
    return _inClassHero(
      slot: slot,
      name: name,
      seasonal: seasonal,
      nowMinutes: nowMinutes,
      place: placeLabel(room, building)?.split(', ').first,
      onTap: onTap,
    );
  }
  final when =
      '${freePeriod
          ? '지금은 공강, 다음'
          : first
          ? '첫'
          : '다음'}'
      ' 수업 ${durationLabel(left)} 뒤 시작';
  final what = '${koreanTime(slot.startMinutes)} $name';
  // "공다A 414호, 공대 다동"은 건물 이름을 아래 줄로 내린다.
  final place = placeLabel(room, building)?.split(', ');
  return HomeHero(
    label: seasonal ? '계절학기 $when' : when,
    title: place?.first ?? name,
    detail: place == null
        ? '${koreanTime(slot.startMinutes)} 시작'
        : [...place.skip(1), what].join(', '),
    object: freePeriod ? HomeObject.coffee : HomeObject.school,
    onTap: onTap,
    // 한참 남았으면 걷는 시간은 아직 필요 없다.
    action: walk != null && left <= 120 ? '길찾기, 걸어서 $walk분' : '길찾기',
    onAction: onDirections,
  );
}

/// 수업 중인 칸. 끝날 때까지 남은 시간을 크게, 수업이 얼마나 지났는지 막대로 보여 준다.
/// 길찾기는 칸을 누르면 뜨는 수업 창에 있다.
HomeHero _inClassHero({
  required ClassTimeSlot slot,
  required String name,
  required bool seasonal,
  required int nowMinutes,
  required String? place,
  required VoidCallback onTap,
}) {
  final left = slot.endMinutes - nowMinutes;
  // 세 자리가 되면 그림과 겹쳐 "2시간 30분"으로 적는다.
  final short = left < 100;
  return HomeHero(
    label: '지금 ${seasonal ? '계절학기 ' : ''}수업 중, 남은 시간',
    title: short ? '$left분 남았어요' : '${durationLabel(left)} 남음',
    count: short ? (left, '분') : null,
    detail: [name, ?place].join(short ? '\n' : ', '),
    period: (
      passed: 1 - left / (slot.endMinutes - slot.startMinutes),
      start: '${koreanTime(slot.startMinutes)} 시작',
      end: '${koreanTime(slot.endMinutes)} 끝',
    ),
    object: HomeObject.woojinReading,
    onTap: onTap,
  );
}

const Color homeInk = UiColors.ink;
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
const TextStyle _periodText = TextStyle(
  color: Color(0xFF5E4A00),
  fontSize: 14,
  height: 1.3,
  letterSpacing: -0.28,
  fontWeight: FontWeight.w600,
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
