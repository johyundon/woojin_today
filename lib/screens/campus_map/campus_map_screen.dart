import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import '../../services/class_schedule_parser.dart';
import '../../services/screen_view_observer.dart';
import '../../services/session_cache.dart';
import '../../theme/app_colors.dart';
import '../../utils/push_until_closed.dart';
import '../../widgets/data_credit.dart';
import '../../widgets/pressable.dart';
import '../../widgets/top_banner.dart';
import 'campus_map_colors.dart';
import 'campus_map_search_screen.dart';
import 'models/campus_building.dart';
import 'models/campus_rooms.dart';
import 'models/geo_point.dart';
import 'models/map_fit.dart';
import 'models/route_classes.dart';
import 'services/campus_route_service.dart';
import 'services/current_location_service.dart';
import 'services/map_tap_gate.dart';
import 'widgets/building_picker_panel.dart';
import 'widgets/building_endpoint_sheet.dart';
import 'widgets/campus_map_top_bar.dart';
import 'widgets/campus_route_header.dart';
import 'widgets/map_mark_icons.dart';

/// "연강 이동" 캠퍼스 지도 화면 (Figma 섹션 "연강", node 6:98~6:102).
///
/// 시간표 화면에서 연강 사이 "이동하기"를 눌러 들어올 때는
/// [initialOriginBuilding]/[initialDestinationBuilding]으로 출발지·목적지를
/// 미리 채운다. 검색에서 건물을 골라 들어올 때는 [initialSelectedBuilding]으로
/// 그 건물을 가운데 두고 선택한 상태로 연다.
class CampusMapScreen extends StatefulWidget {
  const CampusMapScreen({
    super.key,
    this.initialOriginBuilding,
    this.initialDestinationBuilding,
    this.initialSelectedBuilding,
    this.initialRouteClasses,
    this.initialRoomCodes = const {},
    this.locationService,
  });

  /// 테스트에서 가짜 위치를 넣을 때 쓴다(없으면 실제 위치).
  final CurrentLocationService? locationService;

  final String? initialOriginBuilding;
  final String? initialDestinationBuilding;
  final String? initialSelectedBuilding;

  /// 시간표 "강의실 위치 보기"로 들어올 때 찾는 강의실 번호. 그 건물 시트의
  /// 강의실 목록 맨 위에 따로 보여 준다. 다른 길로 열면 비어 있다.
  final Set<String> initialRoomCodes;

  /// 연강 이동으로 들어올 때 앞·뒤 수업. 있으면 길안내 카드에 수업명·시각,
  /// 아래 시트에 여유 시간을 보여 준다.
  final RouteClasses? initialRouteClasses;

  @override
  State<CampusMapScreen> createState() => _CampusMapScreenState();
}

/// 지금 "건물 선택" 패널이 어느 칸을 채우는 중인지. [none]이면 패널이
/// 닫혀있다.
enum _PickerTarget { none, origin, destination }

/// 건물 핀을 지도에 그릴지. 사용자 요청으로 지금은 숨겨 두었다(핀 만드는
/// 코드와 핀을 눌렀을 때 처리는 다시 켤 때를 위해 남겨 둔다).
const bool _showBuildingPins = false;

/// 처음 확대 단계. 새 지도(kakao_map_sdk)는 숫자가 클수록 확대된다(예전 웹
/// 지도의 4단계에 맞춘 값).
const int _initialZoomLevel = 16;

/// 검색·시간표에서 건물을 정해 지도를 볼 때 확대 단계. 캠퍼스 전체(16)로는
/// 핀이 어느 건물에 꽂혔는지 안 보이고, 18은 큰 건물(체육관)이 모서리만
/// 보여서 17(건물과 주변 길이 함께 보임)로 둔다(시뮬레이터 확인 2026-12-09).
const int campusBuildingZoomLevel = 17;

/// 지도를 처음 열 때 확대 단계. 건물을 정해 열면 그 건물이 크게 보이게,
/// 아니면 캠퍼스 전체가 보이게.
int campusMapInitialZoom(CampusBuilding? selected) =>
    selected == null ? _initialZoomLevel : campusBuildingZoomLevel;

/// 길을 아직 안 그렸을 때 지도에 함께 보여 줄 출발·도착 점. 같은 자리는
/// 한 번만 넣는다.
/// 출발·도착 두 곳을 함께 보여 줄 때 비워 둘 화면 가장자리 여백.
/// 위는 출발·도착 카드 + 현재 위치 버튼(카드 아래 16, 높이 약 48) + 핀
/// 높이만큼 비운다. 전에는 카드 아래 40만 비워 도착 핀이 버튼에 가려
/// 지도가 안 옮겨 간 것처럼 보였다(2026-12-10 안드로이드).
EdgeInsets endpointFitMargins({
  required double headerHeight,
  required EdgeInsets safe,
}) {
  // 화면이 막 바뀐 직후엔 헤더 높이 실측값이 기본 화면 것일 수 있어, 출발·
  // 도착 카드 높이(약 160) 이상은 늘 비워 둔다.
  final header = math.max(headerHeight, safe.top + 160);
  return EdgeInsets.fromLTRB(
    64,
    header + 16 + 48 + 48,
    64,
    // 아래 시트(약 190) + 홈 바.
    safe.bottom + 240,
  );
}

/// 출발·도착 칸에 건물을 넣었을 때 지도를 옮길 자리 — 방금 고른 칸의 자리.
/// 두 번째로 고른 곳도 첫 번째처럼 그 건물로 가까이 간다. 전에는 두 곳을 다
/// 담으려고 지도가 멀어져 고른 곳이 작게 보였다(2026-12-10). 고른 칸 자리를
/// 모르면(내 위치를 아직 못 찾음) 다른 칸으로 간다.
GeoPoint? pickedEndpointPoint(
  GeoPoint? origin,
  GeoPoint? destination, {
  required bool pickedOrigin,
}) => pickedOrigin ? origin ?? destination : destination ?? origin;

/// 길안내 시트의 회색 한 줄. 출발·도착이 같은 건물이면 그렇다고 알려 주고,
/// 길을 그렸으면 "걸어서 N분 · Nm", 아니면 아직 비어 있는 칸을 알려 준다.
String? routeSheetSubtitle({
  required CampusRoute? route,
  required String? originLabel,
  required String? destinationLabel,
  required bool sameEndpoints,
  double? farAwayMeters,
}) {
  if (farAwayMeters != null) {
    final km = (farAwayMeters / 1000).toStringAsFixed(1);
    return '학교에서 약 ${km}km 떨어져 있어요. 캠퍼스 안에서만 길을 안내해요';
  }
  if (sameEndpoints) return '출발지와 도착지가 같은 건물이에요';
  if (route != null) {
    return '걸어서 ${route.walkMinutes}분 · ${route.distanceMeters.round()}m';
  }
  if (originLabel == null) return '출발지를 골라 주세요';
  if (destinationLabel == null) return '도착지를 골라 주세요';
  return '$originLabel에서 출발';
}

class _CampusMapScreenState extends State<CampusMapScreen> {
  final _routeService = CampusRouteService();
  late final CurrentLocationService _locationService =
      widget.locationService ?? const CurrentLocationService();

  KakaoMapController? _mapController;

  /// 두 손가락 동작·핀 누름과 함께 오는 "지도를 눌렀다" 신호를 걸러 낸다.
  final _tapGate = MapTapGate();
  CampusBuilding? _origin;
  CampusBuilding? _destination;

  /// 출발점·도착점이 건물 대신 "내 위치"인지. true면 그 칸의 건물은 null이다.
  bool _originIsMe = false;
  bool _destinationIsMe = false;
  CampusBuilding? _selectedBuilding;
  CampusRoute? _route;

  /// 길을 지도에 그릴지. 지도·시트에서 출발지·도착지를 고르면 false로 두고
  /// "경로 보기"를 눌러야 true가 된다. 시간표·"오늘 수업 길찾기"로 두 곳을
  /// 함께 정해 들어오면 바로 true.
  bool _routeRequested = false;
  _PickerTarget _pickerTarget = _PickerTarget.none;

  /// 기기의 현재 위치. 권한이 없거나 못 읽었으면 null(파란 점을 안 그린다).
  GeoPoint? _myLocation;

  /// 현재 위치 버튼을 눌러 위치를 읽는 중이면 true(버튼에 빙글이를 띄운다).
  bool _locating = false;

  /// 지도 빈 곳을 눌러 아래 시트를 접었으면 true. 출발·도착이나 고른
  /// 건물이 바뀌면 다시 편다.
  bool _sheetHidden = false;

  /// 위쪽 카테고리 칩 중 고른 것.
  int? _selectedCategory;

  /// 길안내 중인 두 수업(연강). 출발지·도착지를 직접 바꾸면 지운다.
  RouteClasses? _routeClasses;

  /// 출발지·도착지를 고르는 길안내 화면(시안 3번)이면 true.
  bool get _isRouteMode =>
      _origin != null ||
      _destination != null ||
      _originIsMe ||
      _destinationIsMe;

  /// 출발점·도착점의 좌표. "내 위치"인데 위치를 아직 모르면 null.
  GeoPoint? get _originPoint => _originIsMe ? _myLocation : _pointOf(_origin);
  GeoPoint? get _destinationPoint =>
      _destinationIsMe ? _myLocation : _pointOf(_destination);

  /// 출발점과 도착점이 같은 자리(예: 예술관 → 예술관)면 true. 이때는 길 대신
  /// 그 건물로 지도를 옮기고 같은 건물이라고 알려 준다.
  bool get _sameEndpoints {
    final origin = _originPoint;
    return origin != null && origin == _destinationPoint;
  }

  /// 출발·도착이 "내 위치"인데 캠퍼스 밖 멀리 있으면 캠퍼스까지의 거리(m).
  /// 길 자료가 캠퍼스 안뿐이라, 그대로 계산하면 직선으로 "걸어서 606분"처럼
  /// 나왔다.
  double? get _farAwayMeters {
    final me = _myLocation;
    if (me == null || (!_originIsMe && !_destinationIsMe)) return null;
    final meters = metersToCampus(me);
    return meters > offCampusMeters ? meters : null;
  }

  GeoPoint? _pointOf(CampusBuilding? b) =>
      b == null ? null : GeoPoint(lat: b.lat, lng: b.lng);

  /// 카드·시트에 쓸 출발점·도착점 이름.
  String? get _originLabel => _originIsMe ? '내 위치' : _origin?.name;
  String? get _destinationLabel =>
      _destinationIsMe ? '내 위치' : _destination?.name;

  // 뒤로가기 버튼 + 출발지/목적지 검색바(헤더)의 실제 렌더 높이를 측정해,
  // 경로 배너/건물 선택 패널이 기기(노치 유무 등)에 상관없이 늘 헤더
  // 바로 아래에 오도록 한다(timetable_grid_resize_mixin.dart와 같은
  // GlobalKey 실측 패턴). 측정 전엔 적당한 기본값을 쓴다.
  final _headerKey = GlobalKey();
  double _headerHeight = 120;

  void _scheduleHeaderMeasurement() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final height = _headerKey.currentContext?.size?.height;
      if (height == null || (height - _headerHeight).abs() < 0.5) return;
      setState(() => _headerHeight = height);
    });
  }

  @override
  void initState() {
    super.initState();
    _origin = _findBuilding(widget.initialOriginBuilding);
    _destination = _findBuilding(widget.initialDestinationBuilding);
    _selectedBuilding = _findBuilding(widget.initialSelectedBuilding);
    _routeClasses = widget.initialRouteClasses;
    if (_origin != null && _destination != null) {
      _routeRequested = true;
      _fetchRoute();
    }
    _loadMyLocation();
  }

  @override
  void dispose() {
    _tapGate.dispose();
    super.dispose();
  }

  /// 현재 위치를 읽어 파란 점을 갱신한다. [moveCamera]면(현재 위치 버튼)
  /// 지도도 그 자리로 옮기고, 못 읽으면 안내 배너를 띄운다.
  Future<void> _loadMyLocation({bool moveCamera = false}) async {
    if (moveCamera) {
      if (_locating) return;
      // 이미 아는 위치가 있으면 기다리지 않고 바로 옮긴 뒤, 새 위치로 고친다.
      final known = _myLocation;
      if (known != null) {
        _panTo(known.lat, known.lng);
      }
      setState(() => _locating = true);
    }
    final (:point, :problem) = await _locationService.current();
    final location = point;
    if (!mounted) return;
    if (moveCamera) setState(() => _locating = false);
    if (location == null) {
      if (moveCamera) {
        final (title, message) = locationProblemText(
          problem ?? LocationProblem.notFound,
        );
        showTopBanner(
          context,
          title: title,
          message: message,
          icon: Icons.location_off_rounded,
        );
      }
      return;
    }
    setState(() => _myLocation = location);
    // 출발·도착이 "내 위치"인데 위치를 몰라 길을 못 그렸으면 이제 그린다.
    if ((_originIsMe || _destinationIsMe) && _route == null) {
      await _fetchRoute();
    }
    if (moveCamera) {
      await _panTo(location.lat, location.lng);
    }
  }

  CampusBuilding? _findBuilding(String? name) {
    if (name == null) return null;
    for (final building in campusBuildings) {
      if (building.name == name) return building;
    }
    return null;
  }

  /// 길을 다시 계산한다. [focusOrigin]을 주면(방금 출발·도착을 골랐으면) 길을
  /// 아직 안 그렸어도 고른 곳이 보이게 지도를 옮긴다. 안 옮기면 도착지를
  /// 골라도 지도가 출발지에 머물러 고른 건물이 안 보였다(2026-12-10).
  Future<void> _fetchRoute({bool? focusOrigin}) async {
    final origin = _originPoint;
    final destination = _destinationPoint;
    setState(() => _sheetHidden = false);
    if (_farAwayMeters != null) {
      // 캠퍼스 길 자료로는 안내할 수 없다. 건물 쪽 지도는 보여 준다.
      setState(() => _route = null);
      final point = _originIsMe ? destination : origin;
      if (point != null) {
        await _panTo(point.lat, point.lng, zoomLevel: campusBuildingZoomLevel);
      }
      return;
    }
    if (origin != null && origin == destination) {
      setState(() => _route = null);
      await _panTo(origin.lat, origin.lng, zoomLevel: campusBuildingZoomLevel);
      return;
    }
    if (!_routeRequested || origin == null || destination == null) {
      setState(() => _route = null);
      if (focusOrigin != null) {
        final point = pickedEndpointPoint(
          origin,
          destination,
          pickedOrigin: focusOrigin,
        );
        if (point != null) {
          await _panTo(
            point.lat,
            point.lng,
            zoomLevel: campusBuildingZoomLevel,
          );
        }
      }
      return;
    }

    final route = await _routeService.findRoute(
      origin: origin,
      destination: destination,
    );
    if (!mounted) return;
    setState(() => _route = route);
    await _fitPoints(route.path);
  }

  /// [points]가 모두 위쪽 출발·도착 카드와 아래 시트 사이 빈 곳에 보이도록
  /// 지도를 맞춘다(위·아래 여백을 따로 줘야 카드·시트에 끝이 가리지 않는다).
  Future<void> _fitPoints(List<GeoPoint> points) async {
    if (points.isEmpty) return;
    final screen = MediaQuery.sizeOf(context);
    final margins = endpointFitMargins(
      headerHeight: _headerHeight,
      safe: MediaQuery.paddingOf(context),
    );
    final box = fitBoxWithInsets(
      points,
      width: screen.width,
      height: screen.height,
      top: margins.top,
      bottom: margins.bottom,
      left: margins.left,
      right: margins.right,
    );
    await _mapController?.moveCamera(
      CameraUpdate.fitMapPoints([
        LatLng(box.southWest.lat, box.southWest.lng),
        LatLng(box.northEast.lat, box.northEast.lng),
      ], padding: 0),
    );
  }

  /// 지도를 한 자리로 옮긴다(예전 웹 지도의 panTo). [zoomLevel]을 주면
  /// 확대 단계도 바꾼다.
  Future<void> _panTo(double lat, double lng, {int? zoomLevel}) async {
    final controller = _mapController;
    if (controller == null) return;
    // 확대 단계를 안 주면 카카오 지도 부품이 -1을 보내 지도가 나라 전체
    // 크기로 멀어진다(2026-12-10 iOS 시뮬레이터에서 확인). 늘 지금 단계를 준다.
    final zoom = zoomLevel ?? (await controller.getCameraPosition()).zoomLevel;
    await controller.moveCamera(
      CameraUpdate.newCenterPosition(LatLng(lat, lng), zoomLevel: zoom),
    );
  }

  void _openOriginPicker() => _openEndpointSearch(editingOrigin: true);

  void _openDestinationPicker() => _openEndpointSearch(editingOrigin: false);

  /// 길안내 화면 위 출발·도착 칸을 누르면 검색 화면을 두 칸 모습으로 연다
  /// (예전 "건물 선택" 팝업 대신). 고른 건물을 고른 칸에 넣는다.
  Future<void> _openEndpointSearch({required bool editingOrigin}) async {
    final now = DateTime.now();
    final courses = SessionCache.currentCourses;
    // 검색 화면이 다 닫힌 뒤에 지도를 옮긴다. 닫히는 도중에 옮기면 카카오
    // 지도가 조금 가다 멈춰, 검색한 건물로 가지 않았다(2026-12-10).
    final result = await pushUntilClosed<CampusSearchResult>(
      Navigator.of(context),
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.campusMapSearch),
        builder: (_) => CampusMapSearchScreen(
          todayClasses: todayClasses(courses: courses, now: now),
          now: now,
          endpoints: CampusSearchEndpoints(
            originName: _routeClasses?.fromTitle ?? _originLabel,
            destinationName: _routeClasses?.toTitle ?? _destinationLabel,
            editingOrigin: editingOrigin,
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    final origin = result.origin;
    setState(() {
      if (origin != null) {
        // "오늘 수업 길찾기"를 고르면 두 칸을 함께 채운다.
        _origin = origin;
        _originIsMe = false;
        _destination = result.destination;
        _destinationIsMe = false;
        _routeClasses = result.classes;
        _routeRequested = true;
      } else {
        _routeRequested = false;
        if (result.forOrigin) {
          _origin = result.destination;
          _originIsMe = false;
        } else {
          _destination = result.destination;
          _destinationIsMe = false;
        }
        _routeClasses = null;
      }
      _selectedBuilding = null;
    });
    await _fetchRoute(focusOrigin: result.forOrigin);
  }

  void _closePicker() {
    setState(() => _pickerTarget = _PickerTarget.none);
  }

  Future<void> _onBuildingPicked(String name) async {
    final target = _pickerTarget;
    final building = _findBuilding(name);
    setState(() {
      if (target == _PickerTarget.origin) {
        _origin = building;
        _originIsMe = false;
      } else if (target == _PickerTarget.destination) {
        _destination = building;
        _destinationIsMe = false;
      }
      _pickerTarget = _PickerTarget.none;
      _selectedBuilding = null;
      _routeClasses = null;
      _routeRequested = false;
    });
    await _fetchRoute(focusOrigin: target == _PickerTarget.origin);
  }

  /// 건물 고르기 목록에서 "내 위치"를 골랐을 때.
  Future<void> _onMyLocationPicked() async {
    final target = _pickerTarget;
    setState(() {
      if (target == _PickerTarget.origin) {
        _origin = null;
        _originIsMe = true;
      } else if (target == _PickerTarget.destination) {
        _destination = null;
        _destinationIsMe = true;
      }
      _pickerTarget = _PickerTarget.none;
      _routeClasses = null;
      _routeRequested = false;
    });
    if (_myLocation == null) await _loadMyLocation(moveCamera: true);
    await _fetchRoute(focusOrigin: target == _PickerTarget.origin);
  }

  /// 출발점과 도착점을 바꾼다(수업 시각은 맞지 않게 되니 지운다).
  Future<void> _swapEndpoints() async {
    setState(() {
      final origin = _origin;
      _origin = _destination;
      _destination = origin;
      final originIsMe = _originIsMe;
      _originIsMe = _destinationIsMe;
      _destinationIsMe = originIsMe;
      _routeClasses = null;
    });
    await _fetchRoute();
  }

  /// 위 출발 칸 끝 X — 출발만 비운다(둘 다 비면 기본 화면으로 돌아간다).
  Future<void> _clearOrigin() async {
    setState(() {
      _origin = null;
      _originIsMe = false;
      _routeClasses = null;
    });
    await _fetchRoute();
  }

  /// 위 도착 칸 끝 X — 도착만 비운다.
  Future<void> _clearDestination() async {
    setState(() {
      _destination = null;
      _destinationIsMe = false;
      _routeClasses = null;
    });
    await _fetchRoute();
  }

  /// "경로 보기" — 정해 둔 출발지 → 도착지 길을 지도에 그린다.
  Future<void> _showRoute() async {
    setState(() => _routeRequested = true);
    await _fetchRoute();
  }

  /// 시간표 등에서 바로 길안내로 들어왔는지.
  bool get _openedAsRoute =>
      widget.initialOriginBuilding != null ||
      widget.initialDestinationBuilding != null;

  void _onSystemBack() {
    if (_pickerTarget != _PickerTarget.none) {
      _closePicker();
    } else {
      _onRouteBack();
    }
  }

  /// 길안내 화면의 뒤로가기. 시간표에서 바로 길안내로 들어왔으면 지도를
  /// 닫고, 지도 안에서 길안내로 넘어왔으면 기본 화면으로 돌아간다.
  void _onRouteBack() {
    if (_openedAsRoute) {
      Navigator.of(context).pop();
      return;
    }
    _reset();
  }

  /// 검색 화면(시안 2번)을 연다. 건물을 고르면 그 건물을 아래 시트에,
  /// "오늘 수업 길찾기"를 고르면 출발지 → 도착지 길을 지도에 그린다.
  Future<void> _openSearch() async {
    final now = DateTime.now();
    final courses = SessionCache.currentCourses;
    // 검색 화면이 다 닫힌 뒤에 지도를 옮긴다. 닫히는 도중에 옮기면 카카오
    // 지도가 조금 가다 멈춰, 검색한 건물로 가지 않았다(2026-12-10).
    final result = await pushUntilClosed<CampusSearchResult>(
      Navigator.of(context),
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.campusMapSearch),
        builder: (_) => CampusMapSearchScreen(
          todayClasses: todayClasses(courses: courses, now: now),
          now: now,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final origin = result.origin;
    if (origin == null) {
      _selectBuilding(result.destination);
      return;
    }
    setState(() {
      _origin = origin;
      _destination = result.destination;
      _originIsMe = false;
      _destinationIsMe = false;
      _routeClasses = result.classes;
      _selectedBuilding = null;
      _routeRequested = true;
    });
    await _fetchRoute();
  }

  /// 기본 화면에서 건물을 고른다 — 지도를 그 건물로 옮기고(핀과 아래
  /// 출발·도착 시트가 뜬다), 그려 둔 길은 지운다.
  void _selectBuilding(CampusBuilding? building) {
    setState(() {
      _pickerTarget = _PickerTarget.none;
      _selectedBuilding = building;
      _sheetHidden = false;
      _route = null;
    });
    if (building == null) return;
    _focusBuilding(building);
  }

  /// 지도를 [building]으로 옮기되, 건물이 아래 시트에 가리지 않게 위 검색
  /// 영역과 시트 사이 빈 곳 가운데에 오게 한다(길 맞추기와 같은
  /// [fitBoxWithInsets] 방식). 화면 가운데로 옮기면 건물이 시트 윗선에 반쯤
  /// 가려져 안 움직인 것처럼 보였다(2026-12-10).
  Future<void> _focusBuilding(CampusBuilding building) async {
    final controller = _mapController;
    if (controller == null) return;
    final screen = MediaQuery.sizeOf(context);
    // 강의실이 있는 건물 시트는 화면 절반, 없으면 약 220 높이.
    final sheetHeight = roomsInBuilding(building.name).isEmpty
        ? 220.0
        : screen.height * BuildingEndpointSheet.sheetStops[1];
    // 건물 둘레 약 90m를 빈 곳에 맞춘다. 점 하나로 맞추면 축척을 몰라
    // 건물이 위 검색 영역 뒤로 밀려 올라갔다.
    const span = 0.0008; // 위도 약 90m(예전 17단계 확대와 비슷)
    final box = fitBoxWithInsets(
      [
        GeoPoint(lat: building.lat - span, lng: building.lng - span),
        GeoPoint(lat: building.lat + span, lng: building.lng + span),
      ],
      width: screen.width,
      height: screen.height,
      top: _headerHeight,
      bottom: sheetHeight,
      left: 24,
      right: 24,
    );
    await controller.moveCamera(
      CameraUpdate.fitMapPoints([
        LatLng(box.southWest.lat, box.southWest.lng),
        LatLng(box.northEast.lat, box.northEast.lng),
      ], padding: 0),
    );
  }

  /// 시트의 "출발지"·"도착지" — 고른 건물을 그 칸에 넣는다(다른 칸은 그대로,
  /// 같은 건물이 다른 칸에 있으면 비운다). 길은 바로 그리지 않고 "경로 보기"를
  /// 기다린다. 도착지만 정했고 출발지가 비었으면, 위치를 알 때 내 위치를
  /// 출발지로 넣는다.
  Future<void> _setSelectedAs({required bool origin}) async {
    final building = _selectedBuilding;
    if (building == null) return;
    setState(() {
      if (origin) {
        _origin = building;
        _originIsMe = false;
        if (_destination == building) _destination = null;
      } else {
        _destination = building;
        _destinationIsMe = false;
        if (_origin == building) _origin = null;
        if (_origin == null && !_originIsMe && _myLocation != null) {
          _originIsMe = true;
        }
      }
      _selectedBuilding = null;
      _routeClasses = null;
      _routeRequested = false;
    });
    await _fetchRoute(focusOrigin: origin);
  }

  /// 지도에서 건물 자리를 누르면 그 건물의 "출발지 · 도착지" 시트를 띄운다.
  /// 건물에서 먼 곳을 누르면 아래 시트만 접는다.
  void _onMapTap(LatLng latLng) {
    if (_pickerTarget != _PickerTarget.none) return;
    final building = nearestCampusBuilding(
      GeoPoint(lat: latLng.latitude, lng: latLng.longitude),
    );
    setState(() {
      if (building == null) {
        // 건물이 아닌 곳을 누르면 아래 시트를 접어 지도를 넓게 보여 준다.
        _sheetHidden = true;
      } else {
        _selectedBuilding = building;
        _sheetHidden = false;
      }
    });
  }

  void _onMarkerTap(String markerId) {
    final building = _findBuilding(markerId);
    if (building == null) return;
    // 기본 화면(칩으로 띄운 핀)이면 아래 시트로 보여 준다.
    if (!_isRouteMode) {
      _selectBuilding(building);
      return;
    }
    setState(() => _selectedBuilding = building);
  }

  /// 칩을 누르면 그 종류 장소만 핀으로 띄우고 다 보이게 지도를 맞춘다.
  /// 같은 칩을 다시 누르면 끈다.
  Future<void> _onCategoryTap(int index) async {
    final selected = _selectedCategory == index ? null : index;
    setState(() => _selectedCategory = selected);
    if (selected == null) return;
    final points = [
      for (final b in _categoryPlaces(selected)) LatLng(b.lat, b.lng),
    ];
    if (points.length == 1) {
      await _panTo(points.first.latitude, points.first.longitude);
    } else if (points.isNotEmpty) {
      await _mapController?.moveCamera(
        CameraUpdate.fitMapPoints(points, padding: 80),
      );
    }
  }

  List<CampusBuilding> _categoryPlaces(int index) => [
    for (final name in campusMapCategories[index].places) ?_findBuilding(name),
  ];

  void _reset() {
    setState(() {
      _origin = null;
      _destination = null;
      _originIsMe = false;
      _destinationIsMe = false;
      _route = null;
      _selectedBuilding = null;
      _routeClasses = null;
      _routeRequested = false;
      _sheetHidden = false;
    });
  }

  /// 모든 건물 좌표의 평균 — 지도 초기 중심.
  LatLng get _defaultCenter {
    final avgLat =
        campusBuildings.map((b) => b.lat).reduce((a, b) => a + b) /
        campusBuildings.length;
    final avgLng =
        campusBuildings.map((b) => b.lng).reduce((a, b) => a + b) /
        campusBuildings.length;
    return LatLng(avgLat, avgLng);
  }

  /// 처음 지도 중심. 고른 건물이 있으면 그 건물, 없으면 [_defaultCenter].
  late final LatLng _initialCenter = switch (_selectedBuilding) {
    final b? => LatLng(b.lat, b.lng),
    null => _defaultCenter,
  };

  /// 처음 확대 단계. 고른 건물이 있으면 건물이 크게 보이게.
  late final int _initialZoom = campusMapInitialZoom(_selectedBuilding);

  /// 지도에 올릴 표시들. 칩을 골랐으면 그 종류 장소의 핀(전체 핀은 숨김),
  /// 기본 화면에서 고른 건물, 길안내 중인 출발·도착 건물, 현재 위치.
  List<_MapMark> get _marks {
    final category = _isRouteMode ? null : _selectedCategory;
    final places = category != null
        ? _categoryPlaces(category)
        : (_showBuildingPins ? campusBuildings : const <CampusBuilding>[]);
    // 길안내 중이면 건물인 출발점·도착점에 표시를 단다("내 위치"인 칸은
    // 현재 위치 표시가 대신한다).
    final start = _isRouteMode && !_originIsMe ? _originPoint : null;
    final end = _isRouteMode && !_destinationIsMe ? _destinationPoint : null;
    final picked = _selectedBuilding;
    final location = _myLocation;
    return [
      for (final b in places)
        _MapMark(
          'place:${b.name}',
          MapMarkKind.place,
          GeoPoint(lat: b.lat, lng: b.lng),
          onTap: () => _onMarkerTap(b.name),
        ),
      if (picked != null)
        _MapMark(
          'selected_building',
          MapMarkKind.selectedBuilding,
          GeoPoint(lat: picked.lat, lng: picked.lng),
        ),
      if (start != null) _MapMark('route_start', MapMarkKind.routeStart, start),
      if (end != null) _MapMark('route_end', MapMarkKind.routeEnd, end),
      if (location != null)
        _MapMark('my_location', MapMarkKind.myLocation, location),
    ];
  }

  // 지도에 지금 그려 둔 표시와 길 선. 새 지도는 표시를 직접 넣고 빼야 해서,
  // 화면 상태가 바뀌면 다 지우고 다시 그린다([_syncOverlays]).
  final List<Poi> _drawnPois = [];
  Polyline? _drawnRoute;
  String? _drawnKey;
  final Map<MapMarkKind, PoiStyle> _markStyles = {};
  Future<void> _overlayQueue = Future.value();

  /// build 때마다 부른다. 그릴 내용이 바뀌었을 때만 지도에 다시 그리고,
  /// 그리기는 비동기라 앞 그리기가 끝난 뒤 차례로 한다.
  void _syncOverlays() {
    final controller = _mapController;
    if (controller == null) return;
    final marks = _marks;
    final route = _route;
    final key = [
      for (final m in marks) '${m.id}@${m.point.lat},${m.point.lng}',
      'route:${identityHashCode(route)}',
    ].join('|');
    if (key == _drawnKey) return;
    _drawnKey = key;
    _overlayQueue = _overlayQueue
        .then((_) => _drawOverlays(controller, marks, route))
        .catchError((Object e) => debugPrint('지도 표시 그리기 실패: $e'));
  }

  Future<void> _drawOverlays(
    KakaoMapController controller,
    List<_MapMark> marks,
    CampusRoute? route,
  ) async {
    final labels = controller.labelLayer;
    for (final poi in _drawnPois) {
      await labels.removePoi(poi);
    }
    _drawnPois.clear();
    final line = _drawnRoute;
    _drawnRoute = null;
    if (line != null) await controller.shapeLayer.removePolylineShape(line);
    if (route != null && route.path.length >= 2) {
      _drawnRoute = await controller.shapeLayer.addPolylineShape(
        MapPoint([for (final g in route.path) LatLng(g.lat, g.lng)]),
        PolylineStyle(CampusMapColors.accent, 5),
        PolylineCap.round,
      );
    }
    if (marks.isEmpty) return;
    for (final m in marks) {
      _drawnPois.add(
        await labels.addPoi(
          LatLng(m.point.lat, m.point.lng),
          style: await _styleFor(m.kind),
          // 현재 위치 점이 다른 표시보다 위에 오게 한다.
          rank: m.kind == MapMarkKind.myLocation ? 2 : 1,
          onClick: () {
            _tapGate.suppress();
            m.onTap?.call();
          },
        ),
      );
    }
  }

  /// 표시 종류별 그림(플러터 위젯을 그림으로 바꾼 것). 한 번 만들면 다시 쓴다.
  Future<PoiStyle> _styleFor(MapMarkKind kind) async {
    final cached = _markStyles[kind];
    if (cached != null) return cached;
    final icon = mapMarkIcon(kind);
    return _markStyles[kind] = PoiStyle(
      icon: await KImage.fromWidget(icon.child, icon.size),
      anchor: KPoint(icon.anchor.dx, icon.anchor.dy),
    );
  }

  /// 지금 화면의 출발·도착으로 [routeSheetSubtitle]을 만든다.
  String? _routeSubtitle(CampusRoute? route) => routeSheetSubtitle(
    route: route,
    originLabel: _originLabel,
    destinationLabel: _destinationLabel,
    sameEndpoints: _sameEndpoints,
    farAwayMeters: _farAwayMeters,
  );

  @override
  Widget build(BuildContext context) {
    // 휴대폰의 뒤로가기도 위쪽 뒤로 버튼처럼, 지도 안에서 연 것부터 닫는다.
    return PopScope(
      canPop:
          _pickerTarget == _PickerTarget.none &&
          (!_isRouteMode || _openedAsRoute),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onSystemBack();
      },
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    final route = _route;
    final selected = _selectedBuilding;
    _scheduleHeaderMeasurement();
    _syncOverlays();

    // 위쪽 검색 영역이 흰색이라 상태 표시줄 글자를 어둡게 한다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        // 검색 화면에서 돌아올 때 내려가는 키보드 높이만큼 지도 화면이
        // 줄었다 늘어, 아래 시트가 솟았다 내려오고 지도가 흔들렸다
        // (2026-12-10). 키보드가 떠도 화면 크기를 그대로 둔다.
        resizeToAvoidBottomInset: false,
        backgroundColor: CampusMapColors.background,
        body: Stack(
          children: [
            KakaoMap(
              option: KakaoMapOption(
                position: _initialCenter,
                zoomLevel: _initialZoom,
              ),
              onMapReady: (controller) {
                _mapController = controller;
                _syncOverlays();
                // 시간표·홈 검색에서 건물을 정해 열었으면, 그 건물이 시트에
                // 가리지 않게 올린다.
                final selected = _selectedBuilding;
                if (selected != null && !_isRouteMode) {
                  _focusBuilding(selected);
                }
              },
              // 카카오 건물 이름 글자 위를 눌러도 오도록 땅(terrain) 대신
              // 지도 전체 누름을 받고, 지도가 움직일 때 함께 온 누름은 버린다.
              onMapClick: (_, position) =>
                  _tapGate.tap(() => _onMapTap(position)),
              onCameraMoveStart: (_) => _tapGate.suppress(),
              onCameraMoveEnd: (_, _) => _tapGate.suppress(),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: // 상태 표시줄까지 덮는 흰 영역(아래 모서리만 둥글게).
              Container(
                key: _headerKey,
                decoration: const BoxDecoration(
                  color: CampusMapColors.surface,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                  boxShadow: CampusMapColors.headerShadow,
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    child: !_isRouteMode
                        ? CampusMapTopBar(
                            onBack: () => Navigator.of(context).pop(),
                            onTapSearch: _openSearch,
                            selectedCategory: _selectedCategory,
                            onCategoryTap: _onCategoryTap,
                          )
                        : CampusRouteHeader(
                            onBack: _onRouteBack,
                            originName:
                                _routeClasses?.fromTitle ?? _originLabel,
                            destinationName:
                                _routeClasses?.toTitle ?? _destinationLabel,
                            onTapOrigin: _openOriginPicker,
                            onTapDestination: _openDestinationPicker,
                            onClearOrigin: _clearOrigin,
                            onClearDestination: _clearDestination,
                            onSwap: _swapEndpoints,
                          ),
                  ),
                ),
              ),
            ),
            // 시안대로 현재 위치 버튼은 위쪽 흰 카드 바로 아래 오른쪽에 둔다.
            // 아래 시트를 끌어 올리면 시트가 버튼을 덮도록 시트보다 먼저 그린다.
            if (_pickerTarget == _PickerTarget.none)
              Positioned(
                top: _headerHeight + 16,
                right: 16,
                child: _MyLocationButton(
                  loading: _locating,
                  onTap: () => _loadMyLocation(moveCamera: true),
                ),
              ),
            // 길안내 화면 아래 시트. 출발지·도착지를 다 정하면 "경로 보기"가
            // 켜지고, 누르면 길과 "걸어서 N분"이 나온다. 건물을 골라
            // "출발지 · 도착지" 시트가 떠 있거나, "건물 선택" 패널이 열려
            // 있거나, 지도 빈 곳을 눌렀으면 숨긴다.
            if (_isRouteMode &&
                selected == null &&
                !_sheetHidden &&
                _pickerTarget == _PickerTarget.none)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: RouteSummarySheet(
                  title:
                      _routeClasses?.toRoom ??
                      _destinationLabel ??
                      _originLabel ??
                      '',
                  subtitle: _routeSubtitle(route),
                  onClose: () => setState(() => _sheetHidden = true),
                  showButton:
                      route == null &&
                      !_sameEndpoints &&
                      _farAwayMeters == null,
                  onShowRoute: _originPoint != null && _destinationPoint != null
                      ? _showRoute
                      : null,
                ),
              ),
            // 건물을 고르면 아래 끝에 붙는 "출발지 · 도착지" 시트(시안 "해당
            // 건물 선택 시"). 길안내 화면에서 지도의 건물을 눌러도 같은 시트를
            // 띄운다. 예전 "층별 안내 · 길 찾기" 시트(BuildingSheet)는
            // 사용자 요청으로 숨겨 두었다.
            if (selected != null &&
                !_sheetHidden &&
                _pickerTarget == _PickerTarget.none)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: BuildingEndpointSheet(
                  buildingName: selected.name,
                  rooms: roomsInBuilding(selected.name),
                  highlightedRoomCodes:
                      selected.name == widget.initialSelectedBuilding
                      ? widget.initialRoomCodes
                      : const {},
                  onClose: () => setState(() => _selectedBuilding = null),
                  onSetOrigin: () => _setSelectedAs(origin: true),
                  onSetDestination: () => _setSelectedAs(origin: false),
                ),
              ),
            // 길찾기에 쓰는 길 자료의 출처. 아래쪽 카카오 로고를 가리지 않게
            // 위쪽 흰 카드 바로 아래 왼쪽에 둔다.
            if (_isRouteMode && _pickerTarget == _PickerTarget.none)
              Positioned(
                top: _headerHeight + 16,
                left: 16,
                right: 76,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const DataCredit(
                      links: [
                        (
                          '길 자료: © OpenStreetMap 기여자',
                          'https://www.openstreetmap.org/copyright',
                        ),
                        (
                          'ODbL',
                          'https://opendatacommons.org/licenses/odbl/1-0/',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_pickerTarget != _PickerTarget.none) ...[
              // 패널이 열려있는 동안 지도를 어둡게 깔아 패널에 시선이 가도록
              // 하고, 이 영역을 탭하면 패널이 닫힌다.
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _closePicker,
                  child: Container(color: Colors.black.withValues(alpha: 0.5)),
                ),
              ),
              Positioned(
                top: _headerHeight,
                left: 16,
                right: 16,
                child: BuildingPickerPanel(
                  onSelected: _onBuildingPicked,
                  onSelectMyLocation: _onMyLocationPicked,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 지도 오른쪽의 현재 위치 버튼(흰 둥근 네모 + 조준 아이콘).
class _MyLocationButton extends StatelessWidget {
  const _MyLocationButton({required this.onTap, required this.loading});

  final VoidCallback onTap;

  /// 위치를 읽는 중이면 아이콘 대신 빙글이를 보여 준다.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Pressable.icon(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: CampusMapColors.surface,
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppColors.cardShadow,
        ),
        child: loading
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: CampusMapColors.accent,
                ),
              )
            : const Icon(
                Icons.gps_fixed_rounded,
                color: CampusMapColors.textSecondary,
                size: 22,
                semanticLabel: '현재 위치로 이동',
              ),
      ),
    );
  }
}

/// 지도 위 표시 하나(무엇을, 어떤 모양으로, 어디에, 눌렀을 때 할 일).
class _MapMark {
  const _MapMark(this.id, this.kind, this.point, {this.onTap});

  final String id;
  final MapMarkKind kind;
  final GeoPoint point;
  final VoidCallback? onTap;
}
