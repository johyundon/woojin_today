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
import 'today_row.dart';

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

/// "인문학관 301"처럼 번호로 끝나면 "301호"라고 읽는다. "인102"처럼 건물을 한 글자로
/// 줄여 적었으면 "인문학관 102호"로, "공다A 411"처럼 줄여 적었으면 건물 이름을 뒤에
/// 붙여 준다. 강의실을 모르면 null.
String? placeLabel(String room, CampusBuilding? building) {
  if (room.isEmpty) return null;
  final place = RegExp(r'\d$').hasMatch(room) ? '$room호' : room;
  if (!roomNeedsBuilding(room, building)) return place;
  final short = RegExp(r'^[가-힣](\d+)$').firstMatch(room)?.group(1);
  return short == null
      ? '$place, ${building!.name}'
      : '${building!.name} $short호';
}

/// 홈 맨 위의 회색 칸. 지금 가장 필요한 것 하나를 담고, 우진이가 위로 고개를 내민다.
class NowPanel extends StatelessWidget {
  const NowPanel({super.key, required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  /// 칸 위로 나온 우진이의 높이.
  static const double _peek = 52;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    pressedScale: 0.98,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Stack(
        children: [
          const Positioned(top: 0, right: 26, child: MascotFigure(height: 90)),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: _peek),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(22),
            ),
            child: child,
          ),
        ],
      ),
    ),
  );
}

/// 지금 듣고 있거나 다음에 들을 수업. 몇 분 뒤인지, 어디인지, 언제 나가면 되는지
/// 알려 주고 바로 길을 찾게 한다. 누르면 수업 설명이 뜬다.
class NextClassPanel extends StatefulWidget {
  const NextClassPanel({
    super.key,
    required this.item,
    required this.room,
    required this.nowMinutes,
    required this.color,
    required this.onTap,
    required this.onDirectionsTap,
    this.seasonal = false,
    this.origin,
    this.destination,
  });

  final TodayClass item;

  /// 이번 시간대 강의실. 비어 있으면 강의실을 모르는 것이다.
  final String room;

  /// 00:00부터 지금까지의 분.
  final int nowMinutes;

  /// 시간표에서 이 과목에 쓰는 색.
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onDirectionsTap;

  /// 계절학기 수업인지.
  final bool seasonal;

  /// 오늘 바로 앞 수업 건물과 이 수업 건물. 둘 다 있고 서로 다르면 걷는 시간을
  /// 알려 준다.
  final CampusBuilding? origin;
  final CampusBuilding? destination;

  @override
  State<NextClassPanel> createState() => _NextClassPanelState();
}

class _NextClassPanelState extends State<NextClassPanel> {
  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void didUpdateWidget(NextClassPanel old) {
    super.didUpdateWidget(old);
    if (old.origin?.name != widget.origin?.name ||
        old.destination?.name != widget.destination?.name) {
      _route = null;
      _loadRoute();
    }
  }

  Future<void> _loadRoute() async {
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

  /// 걸어서 몇 분이고 언제 나가면 되는지. 한참 남았으면 아직 알 필요가 없어 null.
  String? _walkText(int left) {
    final walk = _route?.walkMinutes;
    if (walk == null || left <= 0 || left > 120) return null;
    return left > walk
        ? '걸어서 $walk분, ${clockLabel(widget.item.slot.startMinutes - walk)}에 나가요'
        : '걸어서 $walk분, 지금 나가요';
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.item.slot;
    final left = slot.startMinutes - widget.nowMinutes;
    final inClass = left <= 0;
    final place = placeLabel(widget.room, widget.destination);
    final walk = _walkText(left);
    return NowPanel(
      onTap: widget.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              if (widget.seasonal) '계절학기',
              inClass ? '지금 수업 중' : '${durationLabel(left)} 뒤 시작',
            ].join(', '),
            style: todayTitleStyle.copyWith(
              fontSize: 15.5,
              // 한 시간 안이면 빨갛게 알린다.
              color: inClass || left > 60
                  ? UiColors.blueText
                  : UiColors.dueSoft,
            ),
          ),
          const SizedBox(height: 6),
          IntrinsicHeight(
            child: Row(
              children: [
                Container(
                  width: 4,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      WordText(
                        widget.item.course.courseName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: nowTitleStyle,
                      ),
                      WordText(
                        [
                          if (!inClass) formatMinutesAsTime(slot.startMinutes),
                          ?place,
                          if (inClass)
                            '${durationLabel(slot.endMinutes - widget.nowMinutes)} 뒤에 끝나요',
                        ].join(', '),
                        style: todaySubStyle.copyWith(fontSize: 16),
                      ),
                      if (walk != null)
                        WordText(
                          walk,
                          style: todaySubStyle.copyWith(fontSize: 16),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Pressable(
            onTap: widget.onDirectionsTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: UiColors.blue,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '길찾기',
                style: todayTitleStyle.copyWith(
                  color: Colors.white,
                  fontSize: 16.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 오늘 들을 수업이 더 없거나, 아직 모를 때 맨 위에 두는 칸.
class DayPanel extends StatelessWidget {
  const DayPanel({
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
    if (!loaded) return _panel('수업을 불러오고 있어요', '잠시만 기다려 주세요');
    if (!known) return _panel('시간표를 불러오지 못했어요', '눌러서 시간표에서 확인해 주세요');
    if (vacation != null) {
      final days = vacationDays;
      final season = vacation.isSummer ? '여름방학' : '겨울방학';
      if (days == null) {
        return _panel('지금은 $season이에요', '새 학기에 만나요', calendar: true);
      }
      final end = days.end;
      final left = DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
      return _panel(
        left == 0 ? '오늘이 방학 마지막 날이에요' : '$season이 $left일 남았어요',
        '${end.month}월 ${end.day}일까지예요',
        calendar: true,
      );
    }
    final item = upcoming;
    return _panel(
      hadClassesToday ? '오늘 수업 다 끝났어요!' : '오늘은 수업이 없어요',
      item == null
          ? '오늘 하루 푹 쉬어요'
          : '$upcomingDayLabel ${formatMinutesAsTime(item.slot.startMinutes)}에\n'
                '${item.course.courseName} 수업이 있어요',
    );
  }

  Widget _panel(String title, String detail, {bool calendar = false}) =>
      NowPanel(
        onTap: calendar ? onCalendarTap : onTimetableTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WordText(title, style: nowTitleStyle),
            const SizedBox(height: 2),
            WordText(detail, style: todaySubStyle.copyWith(fontSize: 16)),
          ],
        ),
      );
}

const TextStyle nowTitleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 22,
  height: 1.35,
  letterSpacing: -0.9,
  fontWeight: FontWeight.w800,
);
