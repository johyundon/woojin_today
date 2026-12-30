import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../../utils/time_format.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/models/geo_point.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'guide_banner.dart';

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

/// 지금 할 일이 수업일 때의 칸. 어디로, 몇 시에 나가면 되는지 알려 준다.
class ClassBanner extends StatefulWidget {
  const ClassBanner({
    super.key,
    required this.item,
    required this.room,
    required this.nowMinutes,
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
  final VoidCallback onDirectionsTap;

  /// 계절학기 수업인지. 문장 위에 표시를 붙인다.
  final bool seasonal;

  /// 오늘 바로 앞 수업 건물과 이 수업 건물. 둘 다 있고 서로 다르면 걷는 시간을
  /// 알려 준다.
  final CampusBuilding? origin;
  final CampusBuilding? destination;

  @override
  State<ClassBanner> createState() => _ClassBannerState();
}

class _ClassBannerState extends State<ClassBanner> {
  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void didUpdateWidget(ClassBanner old) {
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

  @override
  Widget build(BuildContext context) {
    final slot = widget.item.slot;
    final now = widget.nowMinutes;
    final route = _route;
    final room = widget.room;
    final left = slot.startMinutes - now;
    final inClass = left <= 0;
    // "인문학관 301"처럼 번호로 끝나면 "301호로"라고 읽는다.
    final place = RegExp(r'\d$').hasMatch(room) ? '$room호로' : null;
    final name = widget.item.course.courseName;
    if (inClass) {
      final rest = durationLabel(slot.endMinutes - now);
      return GuideBanner(
        field: UiColors.fieldBlue,
        tag: '지금 수업 중',
        headline: name,
        detail: room.isEmpty ? '$rest 뒤에 끝나요' : '$room, $rest 뒤에 끝나요',
        progress: -left / (slot.endMinutes - slot.startMinutes),
      );
    }
    final headline = place != null
        ? roomNeedsBuilding(room, widget.destination)
              ? '${widget.destination!.name}\n$place 가요'
              : '$place\n가면 돼요'
        : '${durationLabel(left)} 뒤에\n수업이 시작돼요';
    String when() {
      final walk = route?.walkMinutes;
      // 한참 남았을 때 "3시간 뒤에 나가면"은 어색해 두 시간 안에서만 쓴다.
      if (walk == null || left > 120) {
        return '${durationLabel(left)} 뒤에 시작해요';
      }
      final leaveAt = slot.startMinutes - walk;
      return leaveAt > now
          ? '${clockLabel(leaveAt)}에 나가면 딱 맞아요. 걸어서 $walk분'
          : '지금 바로 출발해요. 걸어서 $walk분';
    }

    return GuideBanner(
      field: UiColors.fieldBlue,
      tag: widget.seasonal ? '계절학기' : '다음 수업, $name',
      headline: headline,
      detail: when(),
      buttonLabel: '길찾기',
      buttonIcon: Icons.near_me_rounded,
      onTap: widget.onDirectionsTap,
    );
  }
}

/// 오늘 들을 수업이 더 없거나, 아직 모를 때 보여주는 칸.
class NoClassBanner extends StatelessWidget {
  const NoClassBanner({
    super.key,
    required this.loaded,
    required this.known,
    required this.hasClassesToday,
    required this.allOver,
    required this.endMinutes,
    required this.upcoming,
    required this.upcomingDayLabel,
    required this.onTimetableTap,
    this.vacation,
    this.vacationDays,
    required this.now,
  });

  /// 시간표 조회가 끝났는지.
  final bool loaded;

  /// 시간표를 받았는지. 끝났는데 false면 못 받은 것이라, 수업이 없다고 하지 않는다.
  final bool known;

  /// 오늘 수업이 하나라도 있었는지와, 그 수업이 다 끝났는지.
  final bool hasClassesToday;
  final bool allOver;

  /// 오늘 마지막 수업이 끝나는 시각.
  final int endMinutes;

  /// 다음 수업일의 첫 수업과 그날 이름("내일", "금요일"). 없으면 null.
  final UpcomingClass? upcoming;
  final String upcomingDayLabel;
  final SchoolBreak? vacation;

  /// 방학 첫날과 마지막 날. 며칠 남았는지 알려 준다.
  final ({DateTime start, DateTime end})? vacationDays;
  final DateTime now;
  final VoidCallback onTimetableTap;

  @override
  Widget build(BuildContext context) {
    const field = UiColors.fieldBlue;
    if (!loaded) {
      return GuideBanner(
        field: field,
        tag: '잠시만요',
        headline: '수업 정보를\n불러오는 중이에요',
        loading: true,
        mascot: true,
      );
    }
    if (!known) {
      return GuideBanner(
        field: field,
        tag: '내 시간표',
        headline: '시간표를\n불러오지 못했어요',
        mascot: true,
        detail: '시간표 화면에서 다시 확인해 주세요.',
        buttonLabel: '시간표 보기',
        onTap: onTimetableTap,
      );
    }
    final vacation = this.vacation;
    final item = upcoming;
    final next = item == null
        ? null
        : '$upcomingDayLabel ${formatMinutesAsTime(item.slot.startMinutes)}에 '
              '${item.course.courseName} 수업이 있어요';
    final days = vacationDays;
    if (vacation != null) {
      int count(DateTime from, DateTime to) => DateTime.utc(
        to.year,
        to.month,
        to.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
      final left = days == null ? null : count(now, days.end);
      return GuideBanner(
        field: field,
        mascot: true,
        tag: vacation.isSummer ? '여름방학' : '겨울방학',
        tagIcon: vacation.isSummer
            ? Icons.wb_sunny_rounded
            : Icons.ac_unit_rounded,
        headline: left == null
            ? '지금은\n방학이에요'
            : left == 0
            ? '오늘이 방학\n마지막 날이에요'
            : '방학이\n$left일 남았어요',
        detail: days == null
            ? '푹 쉬고 새 학기에 만나요!'
            : '${days.end.month}월 ${days.end.day}일까지예요',
        progress: days == null
            ? null
            : count(days.start, now) / math.max(1, count(days.start, days.end)),
      );
    }
    final (headline, detail) = !hasClassesToday
        ? ('오늘은\n수업이 없어요', next ?? '오늘 하루 푹 쉬어요.')
        : allOver
        ? ('오늘 수업 다 끝났어요!', next ?? '오늘 하루도 수고했어요!')
        : ('${clockLabel(endMinutes)}이면\n오늘 수업 끝!', next);
    return GuideBanner(
      field: field,
      tag: hasClassesToday ? '오늘 하루' : '쉬는 날',
      mascot: !hasClassesToday,
      headline: headline,
      detail: detail,
      buttonLabel: item == null ? null : '시간표 보기',
      onTap: onTimetableTap,
    );
  }
}
