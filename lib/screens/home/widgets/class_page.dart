import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/mascot_sticker.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/models/geo_point.dart';
import '../../campus_map/services/campus_route_service.dart';
import 'campus_picture.dart';
import 'day_page.dart';

/// 오늘 화면의 수업 한 장. 언제 나가면 되는지, 어디로 가는지와 캠퍼스 그림,
/// "가는 길 보기" 버튼을 보여준다.
class ClassPage extends StatefulWidget {
  const ClassPage({
    super.key,
    required this.item,
    required this.room,
    required this.nowMinutes,
    required this.isNext,
    required this.topInset,
    required this.onDirectionsTap,
    this.seasonal = false,
    this.origin,
    this.destination,
  });

  final TodayClass item;

  /// 이번 시간대 강의실. 비어 있으면 "강의실 정보 없음".
  final String room;

  /// 00:00부터 지금까지의 분.
  final int nowMinutes;

  /// 오늘 아직 안 끝난 수업 중 첫 번째인지(듣고 있는 수업도 포함).
  final bool isNext;
  final double topInset;
  final VoidCallback onDirectionsTap;

  /// 계절학기 수업인지. 문장 위에 표시를 붙인다.
  final bool seasonal;

  /// 오늘 바로 앞 수업 건물과 이 수업 건물. 둘 다 있고 서로 다르면 걷는 길을
  /// 그린다.
  final CampusBuilding? origin;
  final CampusBuilding? destination;

  /// 수업 색: 끝났으면 하늘색, 다음(또는 지금) 수업은 파랑, 그 뒤는 연보라.
  static UiField fieldFor({required bool isNext, required bool isOver}) =>
      isOver
      ? UiColors.aqua
      : isNext
      ? UiColors.fieldBlue
      : UiColors.lilac;

  @override
  State<ClassPage> createState() => _ClassPageState();
}

class _ClassPageState extends State<ClassPage> {
  /// 캠퍼스 길 데이터는 한 번만 읽도록 화면 전체에서 같이 쓴다.
  static final _routeService = CampusRouteService();

  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void didUpdateWidget(ClassPage old) {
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
    if (origin == null ||
        destination == null ||
        origin.name == destination.name) {
      return;
    }
    try {
      final route = await _routeService.findRoute(
        origin: GeoPoint(lat: origin.lat, lng: origin.lng),
        destination: GeoPoint(lat: destination.lat, lng: destination.lng),
      );
      if (!mounted ||
          widget.origin?.name != origin.name ||
          widget.destination?.name != destination.name) {
        return;
      }
      setState(() => _route = route);
    } catch (e) {
      debugPrint('[Home] 걷는 거리 계산 실패: $e');
    }
  }

  static String _duration(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return [
      if (hours > 0) '$hours시간',
      if (hours == 0 || rest > 0) '$rest분',
    ].join(' ');
  }

  static String _clock(int minutes) {
    final hour = minutes ~/ 60 > 12 ? minutes ~/ 60 - 12 : minutes ~/ 60;
    return minutes % 60 == 0 ? '$hour시' : '$hour시 ${minutes % 60}분';
  }

  String _headline() {
    final slot = widget.item.slot;
    final now = widget.nowMinutes;
    if (now >= slot.endMinutes) return '이 수업은\n잘 끝났어요';
    if (now >= slot.startMinutes) {
      return '지금 수업 중이에요\n${_duration(slot.endMinutes - now)} 남았어요';
    }
    final left = slot.startMinutes - now;
    if (!widget.isNext) return '${_clock(slot.startMinutes)}에\n수업이 있어요';
    final route = _route;
    // 한참 남았을 때 "3시간 뒤에 나가면"은 어색해 두 시간 안에서만 쓴다.
    if (route == null || left > 120) return '${_duration(left)} 뒤에\n수업이 시작돼요';
    final leaveIn = left - route.walkMinutes;
    return leaveIn > 0
        ? '${_duration(leaveIn)} 뒤에 나가면\n딱 맞게 도착해요'
        : '지금 바로\n출발해요';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final route = _route;
    final destination = widget.destination;
    final isOver = widget.nowMinutes >= item.slot.endMinutes;
    final professor = item.course.professor.trim();
    final place = widget.room.isEmpty ? '강의실 정보 없음' : widget.room;
    return DayPage(
      field: ClassPage.fieldFor(isNext: widget.isNext, isOver: isOver),
      topInset: widget.topInset,
      tag: widget.seasonal ? '계절학기' : null,
      headline: _headline(),
      detail: [
        '${formatMinutesAsTime(item.slot.startMinutes)} '
            '${item.course.courseName}',
        [place, if (professor.isNotEmpty) '$professor 교수님'].join(', '),
      ].join('\n'),
      picture: destination == null
          ? const MascotFigure(height: 200)
          : CampusPicture(
              place: GeoPoint(lat: destination.lat, lng: destination.lng),
              placeName: destination.name,
              route: route?.path,
              bottomInset: DayPage.buttonHeight + DayPage.buttonBottom,
            ),
      pictureFillsBottom: destination != null,
      buttonLabel: route == null
          ? '가는 길 보기'
          : '걸어서 ${route.walkMinutes}분, 가는 길 보기',
      onTap: widget.onDirectionsTap,
    );
  }
}

/// 오늘 들을 수업이 더 없거나, 아직 모를 때 보여주는 한 장.
class NoClassPage extends StatelessWidget {
  const NoClassPage({
    super.key,
    required this.topInset,
    required this.loaded,
    required this.known,
    required this.hasClassesToday,
    required this.allOver,
    required this.endMinutes,
    required this.upcoming,
    required this.upcomingDayLabel,
    required this.onTimetableTap,
    this.vacation,
  });

  final double topInset;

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
  final VoidCallback onTimetableTap;

  static UiField fieldFor({
    required bool loaded,
    required bool known,
    required bool hasClassesToday,
  }) => !loaded || !known
      ? UiColors.sky
      : hasClassesToday
      ? UiColors.coral
      : UiColors.aqua;

  @override
  Widget build(BuildContext context) {
    final field = fieldFor(
      loaded: loaded,
      known: known,
      hasClassesToday: hasClassesToday,
    );
    if (!loaded) {
      return DayPage(
        field: field,
        topInset: topInset,
        headline: '수업 정보를\n불러오는 중이에요',
        picture: CircularProgressIndicator(color: field.text),
      );
    }
    if (!known) {
      return DayPage(
        field: field,
        topInset: topInset,
        headline: '시간표를 불러오지 못했어요',
        detail: '시간표 화면에서 다시 확인해 주세요.',
        picture: const MascotFigure(height: 200),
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
    final hour = endMinutes ~/ 60 > 12
        ? endMinutes ~/ 60 - 12
        : endMinutes ~/ 60;
    final end = endMinutes % 60 == 0 ? '$hour시' : '$hour시 ${endMinutes % 60}분';
    final (headline, detail) = vacation != null
        ? ('지금은 방학이에요', '푹 쉬고 새 학기에 만나요!')
        : !hasClassesToday
        ? ('오늘은 수업이 없어요', next ?? '오늘 하루 푹 쉬어요.')
        : allOver
        ? ('오늘 수업 다 끝났어요!', next ?? '오늘 하루도 수고했어요!')
        : ('$end이면\n오늘 수업 끝!', next);
    return DayPage(
      field: field,
      topInset: topInset,
      tag: vacation == null
          ? null
          : vacation.isSummer
          ? '여름방학'
          : '겨울방학',
      tagIcon: vacation == null
          ? null
          : vacation.isSummer
          ? Icons.wb_sunny_rounded
          : Icons.ac_unit_rounded,
      headline: headline,
      detail: detail,
      picture: const MascotFigure(height: 210),
      buttonLabel: item == null ? null : '시간표 보기',
      onTap: onTimetableTap,
    );
  }
}
