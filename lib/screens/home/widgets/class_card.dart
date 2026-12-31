import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/mascot_sticker.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/word_text.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/models/geo_point.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'home_card.dart';

/// [room]이 "공다A 411"처럼 줄여 적혀 있어 건물 이름([building])을 함께 알려 줘야
/// 하는지. "인문학관 301"처럼 이름이 이미 있으면 false.
bool roomNeedsBuilding(String room, CampusBuilding? building) =>
    building != null &&
    room.isNotEmpty &&
    !room.replaceAll(' ', '').contains(building.name.replaceAll(' ', ''));

/// 캠퍼스 길 데이터는 한 번만 읽도록 앱 전체에서 같이 쓴다.
final _routeService = CampusRouteService();

/// 두 건물 사이의 걷는 길. 건물을 모르거나 같은 건물이면 null.
Future<CampusRoute?> campusRouteBetween(
  CampusBuilding? origin,
  CampusBuilding? destination,
) async {
  if (origin == null ||
      destination == null ||
      origin.name == destination.name) {
    return null;
  }
  try {
    return await _routeService.findRoute(
      origin: GeoPoint(lat: origin.lat, lng: origin.lng),
      destination: GeoPoint(lat: destination.lat, lng: destination.lng),
    );
  } catch (e) {
    debugPrint('[Home] 걷는 거리 계산 실패: $e');
    return null;
  }
}

/// "1시간 20분"처럼 걸리는 시간.
String durationLabel(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [
    if (hours > 0) '$hours시간',
    if (hours == 0 || rest > 0) '$rest분',
  ].join(' ');
}

/// "1시 30분"처럼 12시간으로 말하는 시각.
String clockLabel(int minutes) {
  final hour = minutes ~/ 60 > 12 ? minutes ~/ 60 - 12 : minutes ~/ 60;
  return minutes % 60 == 0 ? '$hour시' : '$hour시 ${minutes % 60}분';
}

/// 오늘 남은 수업 카드. 가장 가까운 수업([main])은 크게 그리고 몇 분 뒤인지,
/// 언제 나가면 되는지, 길찾기까지 함께 둔다. 누르면 수업 설명이 뜬다.
class ClassCard extends StatefulWidget {
  const ClassCard({
    super.key,
    required this.item,
    required this.room,
    required this.nowMinutes,
    required this.main,
    required this.onTap,
    required this.onDirectionsTap,
    required this.onSyllabusTap,
    this.seasonal = false,
    this.origin,
    this.destination,
  });

  final TodayClass item;

  /// 이번 시간대 강의실. 비어 있으면 강의실을 모르는 것이다.
  final String room;

  /// 00:00부터 지금까지의 분.
  final int nowMinutes;
  final bool main;
  final VoidCallback onTap;
  final VoidCallback onDirectionsTap;
  final VoidCallback onSyllabusTap;

  /// 계절학기 수업인지. 카드 위에 표시를 붙인다.
  final bool seasonal;

  /// 오늘 바로 앞 수업 건물과 이 수업 건물. 둘 다 있고 서로 다르면 걷는 시간을
  /// 알려 준다.
  final CampusBuilding? origin;
  final CampusBuilding? destination;

  @override
  State<ClassCard> createState() => _ClassCardState();
}

class _ClassCardState extends State<ClassCard> {
  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void didUpdateWidget(ClassCard old) {
    super.didUpdateWidget(old);
    if (old.main != widget.main ||
        old.origin?.name != widget.origin?.name ||
        old.destination?.name != widget.destination?.name) {
      _route = null;
      _loadRoute();
    }
  }

  Future<void> _loadRoute() async {
    if (!widget.main) return;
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

  /// "인102"처럼 건물을 한 글자로 줄여 적은 강의실의 번호.
  String? get _shortNumber => _needsBuilding
      ? RegExp(r'^[가-힣](\d+)$').firstMatch(widget.room)?.group(1)
      : null;

  bool get _needsBuilding => roomNeedsBuilding(widget.room, widget.destination);

  /// "인문학관 301"처럼 번호로 끝나면 "301호"라고 읽는다. "인102"는 "인문학관 102호".
  String get _place {
    if (_shortNumber case final number?) {
      return '${widget.destination!.name} $number호';
    }
    return RegExp(r'\d$').hasMatch(widget.room)
        ? '${widget.room}호'
        : widget.room;
  }

  /// 줄여 적힌 강의실일 때만 함께 적는 건물 이름.
  String? get _building =>
      _needsBuilding && _shortNumber == null ? widget.destination!.name : null;

  /// 건물 이름과 걸어서 몇 분인지. 둘 다 모르면 null.
  String? _wayText(int left) {
    final walk = _route?.walkMinutes;
    // 한참 남았을 때는 언제 나갈지 아직 알 필요가 없다.
    final near = walk != null && left <= 120;
    final leaveIn = near ? left - walk : 0;
    final text = [
      ?_building,
      if (near)
        leaveIn > 0
            ? '걸어서 $walk분, ${clockLabel(widget.item.slot.startMinutes - walk)}에 나가요'
            : '걸어서 $walk분, 지금 나가요',
    ].join('\n');
    return text.isEmpty ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.item.slot;
    final name = widget.item.course.courseName;
    final start = formatMinutesAsTime(slot.startMinutes);
    if (!widget.main) {
      return HomeCard(
        onTap: widget.onTap,
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(start, style: homeSubStyle),
            WordText(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: homeSmallTitleStyle,
            ),
          ],
        ),
        bottom: WordText(
          [if (widget.room.isNotEmpty) _place, ?_building].join('\n'),
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: homeSubStyle,
        ),
      );
    }
    final left = slot.startMinutes - widget.nowMinutes;
    final inClass = left <= 0;
    final end = '${durationLabel(slot.endMinutes - widget.nowMinutes)} 뒤에 끝나요';
    final way = inClass ? _building : _wayText(left);
    return HomeCard(
      large: true,
      onTap: widget.onTap,
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              if (widget.seasonal) '계절학기',
              inClass ? '지금 수업 중' : '${durationLabel(left)} 뒤 시작',
            ].join(', '),
            style: homeTagStyle.copyWith(
              // 한 시간 안이면 빨갛게 알린다.
              color: inClass || left > 60 ? UiColors.blueText : null,
            ),
          ),
          WordText(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: homeCardTitleStyle,
          ),
          WordText(
            [
              if (!inClass) start,
              if (widget.room.isNotEmpty) _place,
              if (inClass) end,
            ].join(', '),
            style: homeSubStyle,
          ),
          if (way != null) WordText(way, style: homeSubStyle),
          if (inClass) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: -left / (slot.endMinutes - slot.startMinutes),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: UiColors.blue,
              backgroundColor: UiColors.chip,
            ),
          ],
        ],
      ),
      bottom: Container(
        margin: const EdgeInsets.only(top: 10),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: UiColors.line, width: 1.5)),
        ),
        child: Row(
          children: [
            _action('길찾기', UiColors.blueText, widget.onDirectionsTap),
            const SizedBox(width: 18),
            _action('강의계획서', UiColors.ink, widget.onSyllabusTap),
          ],
        ),
      ),
    );
  }

  Widget _action(String label, Color color, VoidCallback onTap) => Pressable(
    onTap: onTap,
    child: Container(
      color: Colors.transparent,
      padding: const EdgeInsets.only(top: 11, bottom: 5),
      child: Text(
        label,
        style: homeSubStyle.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

/// 오늘 들을 수업이 더 없거나, 아직 모를 때 맨 앞에 두는 카드. 우진이가 알려 준다.
class DayCard extends StatelessWidget {
  const DayCard({
    super.key,
    required this.loaded,
    required this.known,
    required this.hadClassesToday,
    required this.upcoming,
    required this.upcomingDayLabel,
    required this.onTimetableTap,
    required this.onCalendarTap,
    this.vacation,
    this.vacationDays,
    required this.now,
  });

  /// 시간표 조회가 끝났는지.
  final bool loaded;

  /// 시간표를 받았는지. 끝났는데 false면 못 받은 것이라, 수업이 없다고 하지 않는다.
  final bool known;

  /// 오늘 수업이 있었는지(있었으면 다 끝난 것이다).
  final bool hadClassesToday;

  /// 다음 수업일의 첫 수업과 그날 이름("내일", "금요일"). 없으면 null.
  final UpcomingClass? upcoming;
  final String upcomingDayLabel;
  final SchoolBreak? vacation;

  /// 방학 첫날과 마지막 날. 며칠 남았는지 알려 준다.
  final ({DateTime start, DateTime end})? vacationDays;
  final DateTime now;
  final VoidCallback onTimetableTap;
  final VoidCallback onCalendarTap;

  @override
  Widget build(BuildContext context) {
    final vacation = this.vacation;
    if (!loaded) {
      return _card('수업을 불러오고 있어요', '잠시만 기다려 주세요');
    }
    if (!known) {
      return _card('시간표를 불러오지 못했어요', '시간표에서 확인해 주세요');
    }
    if (vacation != null) {
      final days = vacationDays;
      final season = vacation.isSummer ? '여름방학' : '겨울방학';
      if (days == null) {
        return _card('지금은 $season이에요', '새 학기에 만나요', calendar: true);
      }
      final end = days.end;
      final left = DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
      return _card(
        left == 0 ? '오늘이 방학 마지막 날이에요' : '$season이 $left일 남았어요',
        '${end.month}월 ${end.day}일까지예요',
        calendar: true,
      );
    }
    final item = upcoming;
    return _card(
      hadClassesToday ? '오늘 수업 다 끝났어요!' : '오늘은 수업이 없어요',
      item == null
          ? '오늘 하루 푹 쉬어요'
          : '$upcomingDayLabel ${formatMinutesAsTime(item.slot.startMinutes)}에\n'
                '${item.course.courseName} 수업이 있어요',
    );
  }

  Widget _card(String title, String? detail, {bool calendar = false}) {
    final onTap = calendar ? onCalendarTap : onTimetableTap;
    return HomeCard(
      large: true,
      dark: true,
      onTap: onTap,
      behind: const MascotFigure(height: 108),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WordText(
            title,
            style: homeCardTitleStyle.copyWith(color: Colors.white),
          ),
          if (detail != null)
            Padding(
              // 오른쪽 아래의 우진이와 겹치지 않게 비워 둔다.
              padding: const EdgeInsets.only(top: 3, right: 64),
              child: WordText(
                detail,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: homeSubStyle.copyWith(color: const Color(0xFFC3C8D2)),
              ),
            ),
        ],
      ),
      bottom: Padding(
        padding: const EdgeInsets.only(top: 12, right: 70),
        child: Text(
          calendar ? '학사일정 보기' : '시간표 보기',
          style: homeSubStyle.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
