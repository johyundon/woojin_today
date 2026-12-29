import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/school_break.dart';
import '../../../utils/time_format.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/app_card.dart';
import '../../campus_map/models/campus_building.dart';
import '../../campus_map/models/geo_point.dart';
import '../../campus_map/services/campus_route_service.dart';

/// 홈 맨 위의 수업 카드. 다음 수업까지 남은 시간, 이름·시각·강의실, "가는 길
/// 보기" 버튼을 보여주고, 그 뒤에 수업이 더 있으면 한 줄로 덧붙인다.
/// [next]가 null이면 시간표를 아직 못 불러왔거나(= ![timetableLoaded]) 오늘
/// 남은 수업이 없는 경우라, 대신 "수업 없음" 안내 + [upcoming](다음
/// 수업일의 첫 수업)을 보여준다.
class NextClassCard extends StatelessWidget {
  const NextClassCard({
    super.key,
    required this.next,
    required this.nowMinutes,
    required this.timetableLoaded,
    this.timetableKnown = true,
    this.after,
    this.afterRoom = '',
    required this.hasClassesToday,
    required this.upcoming,
    required this.upcomingDayLabel,
    required this.onDirectionsTap,
    required this.onTimetableTap,
    this.vacation,
    this.seasonal = false,
    this.room = '',
    this.walkOrigin,
    this.walkDestination,
  });

  final TodayClass? next;

  /// 00:00부터 지금까지의 분. 수업 중인지 볼 때 쓴다.
  final int nowMinutes;

  /// 시간표 조회가 끝났는지. 끝나기 전에는 [next]/[hasClassesToday]/
  /// [upcoming]이 아직 신뢰할 수 없는 기본값이라 로딩 상태만 보여준다.
  final bool timetableLoaded;

  /// 시간표를 받았는지. 조회가 끝났는데 false면 못 받은 것이라, 수업이 없다고
  /// 하지 않는다.
  final bool timetableKnown;

  /// 오늘 [next] 다음에 있는 수업과 그 강의실. 없으면 null.
  final TodayClass? after;
  final String afterRoom;

  /// 오늘 요일에 애초에 수업이 하나라도 있었는지(이미 다 끝났더라도 true).
  /// [next]가 null일 때 "공강"과 "오늘 수업 다 끝남"을 구분하는 데 쓴다.
  final bool hasClassesToday;

  /// 다음 수업일의 첫 수업. [next]가 null일 때만 쓰고, 일주일 내내 수업이
  /// 없으면 null(이 경우 안내 블록을 보여주지 않는다).
  final UpcomingClass? upcoming;

  /// [upcoming]이 있는 날을 가리키는 라벨("내일" 또는 "금요일" 등).
  final String upcomingDayLabel;

  /// 방학이라 들을 수업이 없을 때 그 방학. 공강 안내 대신 방학 문구를 보여준다.
  final SchoolBreak? vacation;

  /// [next]가 계절학기 수업인지. 카드에 "계절학기" 표시를 붙인다.
  final bool seasonal;

  /// "가는 길 보기" 버튼(캠퍼스 지도 열기).
  final VoidCallback onDirectionsTap;

  /// [upcoming] 블록의 "시간표 보기" 버튼을 눌렀을 때.
  final VoidCallback onTimetableTap;

  /// [next]의 이번 시간대 강의실. 비어 있으면 "강의실 정보 없음".
  final String room;

  /// 오늘 바로 앞 수업 건물과 [next] 강의실 건물. 둘 다 있고 서로 다르면
  /// 버튼 오른쪽에 "걸어서 N분"을 보여준다.
  final CampusBuilding? walkOrigin;
  final CampusBuilding? walkDestination;

  @override
  Widget build(BuildContext context) {
    final item = next;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: !timetableLoaded
          ? _loading()
          : item != null
          ? _content(item)
          : timetableKnown
          ? _empty()
          : _unknown(),
    );
  }

  static const _titleStyle = TextStyle(
    color: UiColors.ink,
    fontSize: 21,
    height: 1.35,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w700,
  );

  static const _subStyle = TextStyle(
    color: UiColors.sub,
    fontSize: 14.5,
    height: 1.45,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w500,
  );

  static const _divider = Padding(
    padding: EdgeInsets.symmetric(vertical: 14),
    child: Divider(height: 1, thickness: 1, color: UiColors.line),
  );

  /// "20분 뒤", 수업 중이면 "50분 남음".
  static String _remaining(int minutes, {required bool ongoing}) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    final time = [
      if (hours > 0) '$hours시간',
      if (hours == 0 || rest > 0) '$rest분',
    ].join(' ');
    return ongoing ? '$time 남음' : '$time 뒤';
  }

  Widget _loading() {
    return const Row(
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: UiColors.blue,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            '수업 정보를 불러오는 중이에요',
            style: TextStyle(
              color: UiColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty() {
    final vacation = this.vacation;
    final (headline, subtitle) = vacation != null
        ? ('지금은 방학이에요', '푹 쉬고 새 학기에 만나요!')
        : hasClassesToday
        ? ('오늘 수업 다 끝났어요!', '오늘 하루도 수고했어요!')
        : ('오늘은 수업이 없어요', '오늘 하루 푹 쉬어요.');
    final item = upcoming;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vacation != null) ...[
          _Tag(
            icon: vacation.isSummer
                ? Icons.wb_sunny_rounded
                : Icons.ac_unit_rounded,
            label: vacation.isSummer ? '여름방학' : '겨울방학',
          ),
          const SizedBox(height: 8),
        ],
        Text(headline, style: _titleStyle),
        const SizedBox(height: 2),
        Text(subtitle, style: _subStyle),
        if (item != null) ...[
          _divider,
          _ClassRow(
            time:
                '$upcomingDayLabel\n'
                '${formatMinutesAsTime(item.slot.startMinutes)}',
            title: item.course.courseName,
          ),
          const SizedBox(height: 14),
          _WideButton(label: '시간표 보기', onTap: onTimetableTap),
        ],
      ],
    );
  }

  Widget _unknown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('시간표를 불러오지 못했어요', style: _titleStyle),
        const SizedBox(height: 2),
        const Text('시간표 화면에서 다시 확인해 주세요.', style: _subStyle),
        const SizedBox(height: 14),
        _WideButton(label: '시간표 보기', onTap: onTimetableTap),
      ],
    );
  }

  Widget _content(TodayClass item) {
    final ongoing = nowMinutes >= item.slot.startMinutes;
    final minutes =
        (ongoing ? item.slot.endMinutes : item.slot.startMinutes) - nowMinutes;
    final after = this.after;
    final professor = item.course.professor.trim();
    final place = room.isEmpty ? '강의실 정보 없음' : room;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(ongoing ? '지금 수업' : '다음 수업', style: _subStyle),
            if (seasonal) ...[
              const SizedBox(width: 6),
              const _Tag(label: '계절학기'),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _remaining(minutes, ongoing: ongoing),
                maxLines: 1,
                textAlign: TextAlign.end,
                style: _subStyle.copyWith(
                  color: UiColors.blueText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          item.course.courseName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle,
        ),
        const SizedBox(height: 2),
        Text(
          [
            '${formatMinutesAsTime(item.slot.startMinutes)}, $place',
            if (professor.isNotEmpty) '$professor 교수님',
          ].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _subStyle,
        ),
        const SizedBox(height: 14),
        _WalkRoute(
          origin: walkOrigin,
          destination: walkDestination,
          builder: (context, route) => _WideButton(
            label: '가는 길 보기',
            trailing: route == null ? null : '걸어서 ${route.walkMinutes}분',
            onTap: onDirectionsTap,
          ),
        ),
        if (after != null) ...[
          _divider,
          _ClassRow(
            time: formatMinutesAsTime(after.slot.startMinutes),
            title: after.course.courseName,
            subtitle: afterRoom.isEmpty ? '강의실 정보 없음' : afterRoom,
          ),
        ],
      ],
    );
  }
}

/// 카드 아래쪽의 수업 한 줄: 왼쪽에 시각, 오른쪽에 이름과 강의실.
class _ClassRow extends StatelessWidget {
  const _ClassRow({required this.time, required this.title, this.subtitle});

  final String time;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Row(
      children: [
        Text(
          time,
          style: const TextStyle(
            color: UiColors.sub,
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: rowTitleStyle,
              ),
              if (subtitle != null)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: rowSubStyle,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 카드 맨 위의 작은 표시("계절학기", "겨울방학").
class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: UiColors.blueSoft,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: UiColors.blue),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: UiColors.blueText,
              fontSize: 13,
              height: 1.4,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// 앞 수업 건물에서 다음 수업 건물까지 걷는 시간을 구해 [builder]에 넘긴다.
/// 못 구하면(첫 수업, 같은 건물, 건물을 못 찾음) null을 넘긴다.
class _WalkRoute extends StatefulWidget {
  const _WalkRoute({
    required this.origin,
    required this.destination,
    required this.builder,
  });

  final CampusBuilding? origin;
  final CampusBuilding? destination;
  final Widget Function(BuildContext context, CampusRoute? route) builder;

  @override
  State<_WalkRoute> createState() => _WalkRouteState();
}

class _WalkRouteState extends State<_WalkRoute> {
  /// 캠퍼스 길 데이터는 한 번만 읽도록 화면 전체에서 같이 쓴다.
  static final _routeService = CampusRouteService();

  CampusRoute? _route;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_WalkRoute oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.origin?.name != widget.origin?.name ||
        oldWidget.destination?.name != widget.destination?.name) {
      _route = null;
      _load();
    }
  }

  Future<void> _load() async {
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

  @override
  Widget build(BuildContext context) => widget.builder(context, _route);
}

/// 카드 폭을 꽉 채우는 파란 버튼. [trailing]은 글자 옆에 옅게 붙는다.
class _WideButton extends StatelessWidget {
  const _WideButton({required this.label, required this.onTap, this.trailing});

  final String label;
  final String? trailing;
  final VoidCallback onTap;

  static const _style = TextStyle(
    color: Colors.white,
    fontSize: 15.5,
    height: 1.4,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: UiColors.blue,
          borderRadius: BorderRadius.circular(11),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Text(label, style: _style),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                Text(
                  trailing,
                  style: _style.copyWith(
                    color: const Color(0xFFD6E8FC),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
