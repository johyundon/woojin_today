import 'course_catalog_service.dart';
import 'my_timetable_service.dart';
import 'student_info_service.dart';

/// 화면을 옮길 때마다 같은 세션(jsessionId/wmonid/userId2)으로 같은 API를
/// 반복 호출하지 않도록 하는 가벼운 인메모리 캐시.
///
/// 화면들은 `ServiceFactory`로 받은 서비스 인스턴스를 직접 호출하는 대신, 이
/// 클래스의 `getXxx` 메서드에 그 서비스 인스턴스를 넘겨 호출한다. 캐시 키에
/// 세션 식별자를 포함시켜, 세션이 바뀌었는데 [clear]를 놓친 경우에도 다른
/// 세션의 캐시를 잘못 재사용하지 않게 방어한다(식별자가 다르면 캐시 미스).
///
/// 실패한 요청(예외)은 캐시에 저장하지 않는다 — 다음 호출에서 다시 시도된다.
/// 같은 요청이 아직 진행 중이면(홈과 시간표가 거의 동시에 여는 경우 등) 새로
/// 보내지 않고 진행 중인 요청의 결과를 함께 기다린다.
///
/// 로그아웃하면 다른 학생이 같은 기기로 재로그인할 수 있으므로, 로그아웃
/// 처리 지점([home_screen.dart]의 `AvatarMenuAction.logout` 분기)에서 반드시
/// [clear]를 호출해 캐시를 비워야 한다.
class SessionCache {
  SessionCache._();

  static final Map<String, StudentInfoResponse> _studentInfoCache = {};
  static final Map<String, List<CourseCatalogItem>> _courseCatalogCache = {};
  static final Map<String, MyTimetableResponse> _myTimetableCache = {};

  /// 개설과목이 비어 왔을 때 그 시각. 빈 목록은 [_emptyCatalogRetryAfter]
  /// 동안만 기억하고, 그 뒤에는 다시 물어본다.
  static final Map<String, DateTime> _emptyCatalogAt = {};
  static const _emptyCatalogRetryAfter = Duration(minutes: 10);

  /// 아직 응답을 기다리는 요청. 끝나면(성공이든 실패든) 지운다.
  static final Map<String, Future<Object>> _inFlight = {};

  /// [key]로 진행 중인 요청이 있으면 그 결과를 같이 기다리고, 없으면 [load]를
  /// 시작한다. [forceRefresh]면 진행 중인 요청에 끼지 않고 새로 보낸다.
  static Future<T> _shareInFlight<T extends Object>(
    String key,
    bool forceRefresh,
    Future<T> Function() load,
  ) {
    final pending = _inFlight[key];
    if (!forceRefresh && pending != null) return pending as Future<T>;
    final future = load();
    _inFlight[key] = future;
    future.whenComplete(() {
      if (identical(_inFlight[key], future)) _inFlight.remove(key);
    }).ignore();
    return future;
  }

  /// 로그인할 때 학교 홈페이지가 준 쿠키(`PortalLoginResult.homepageCookie`).
  /// 로그인한 사람만 보이는 홈페이지 게시판(종합강의시간표 공지)에 쓴다.
  /// 로그인 화면·자동 로그인(스플래시)에서 채우고 [clear]로 지운다.
  static String? homepageCookie;

  /// 이번 학기 내 시간표. 로그인 정보가 없는 화면(캠퍼스 지도 검색의 "오늘
  /// 수업" 등)이 이미 받아 둔 시간표를 다시 쓰려고 둔다. 시간표 화면에서 다른
  /// 학기를 보기만 해도 바뀌면 안 되므로, 이번 학기를 받은 화면(홈·시간표)이
  /// 직접 채운다.
  static MyTimetableResponse? lastMyTimetable;

  /// 방학·계절학기 기간에 지금 듣는 과목(계절학기 과목, 안 들으면 빈 목록).
  /// 학기 중이거나 아직 모르면 null. 홈이 학사일정을 보고 채운다.
  static List<CourseCatalogItem>? breakCourses;

  /// 오늘 수업을 셀 때 쓰는 과목. 방학에는 [breakCourses]만 쓴다.
  static List<CourseCatalogItem> get currentCourses =>
      breakCourses ?? lastMyTimetable?.courses ?? const [];

  /// 지금 로그인한 학생의 학번. 로그인 직후([postLoginScreen])에 채우고 [clear]로
  /// 지운다. 학번별로 나눠 저장하는 기기 데이터(캘린더 일정)가 쓴다.
  static String? userId;

  /// [StudentInfoServiceBase.fetchStudentInfo] 결과를 [userId2] 기준으로
  /// 캐싱한다. 이 서비스 호출은 jsessionId/wmonid를 쓰지 않으므로(명세:
  /// SUGANG_SIMPLE_COOKIE 패턴) 키에도 포함하지 않는다.
  static Future<StudentInfoResponse> getStudentInfo(
    StudentInfoServiceBase service, {
    required String userId2,
    bool forceRefresh = false,
  }) async {
    final key = userId2;
    if (!forceRefresh) {
      final cached = _studentInfoCache[key];
      if (cached != null) return cached;
    }
    return _shareInFlight('studentInfo:$key', forceRefresh, () async {
      final result = await service.fetchStudentInfo(userId2: userId2);
      _studentInfoCache[key] = result;
      return result;
    });
  }

  /// [CourseCatalogServiceBase.fetchCourseCatalog] 결과를 세션 식별자 +
  /// 조회 파라미터 기준으로 캐싱한다.
  ///
  /// [userId]는 캐시 키에 포함하지 않는다 — 개설과목 조회는 공개 데이터라
  /// userId 값과 무관하게 같은 결과를 돌려준다(`course_catalog_service.dart`
  /// 문서: "공개 데이터 조회라 user_id/userId는 고정값(기본 guest)을 넣어도
  /// 동작한다"). home_screen.dart(userId 생략)와 timetable_screen.dart
  /// (userId: 본인 userId2 전달)처럼 호출부마다 이 값이 달라도, 같은
  /// 세션·학기·필터 조회라면 캐시를 공유해야 중복 호출이 사라진다.
  static Future<List<CourseCatalogItem>> getCourseCatalog(
    CourseCatalogServiceBase service, {
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    String icKwa = '%',
    String? icKwa1,
    String? userId,
    bool forceRefresh = false,
  }) async {
    final key = '$jsessionId:$wmonid:$year:$semester:$icKwa:$icKwa1';
    if (!forceRefresh) {
      final cached = _courseCatalogCache[key];
      if (cached != null) return cached;
      final emptyAt = _emptyCatalogAt[key];
      if (emptyAt != null &&
          DateTime.now().difference(emptyAt) < _emptyCatalogRetryAfter) {
        return const [];
      }
    }
    return _shareInFlight('courseCatalog:$key', forceRefresh, () async {
      final result = await service.fetchCourseCatalog(
        year: year,
        semester: semester,
        jsessionId: jsessionId,
        wmonid: wmonid,
        icKwa: icKwa,
        icKwa1: icKwa1,
        userId: userId,
        // 다시 시도처럼 새로 받으라는 요청이면 기기에 저장된 목록도 건너뛴다.
        forceRefresh: forceRefresh,
      );
      if (result.isEmpty) {
        _emptyCatalogAt[key] = DateTime.now();
      } else {
        _courseCatalogCache[key] = result;
      }
      return result;
    });
  }

  /// [MyTimetableServiceBase.fetchMyTimetable] 결과를 세션 식별자 + 조회
  /// 파라미터 기준으로 캐싱한다.
  static Future<MyTimetableResponse> getMyTimetable(
    MyTimetableServiceBase service, {
    required int year,
    required int semester,
    required String jsessionId,
    required String wmonid,
    required String userId2,
    bool forceRefresh = false,
  }) async {
    final key = '$jsessionId:$wmonid:$userId2:$year:$semester';
    if (!forceRefresh) {
      final cached = _myTimetableCache[key];
      if (cached != null) return cached;
    }
    return _shareInFlight('myTimetable:$key', forceRefresh, () async {
      final result = await service.fetchMyTimetable(
        year: year,
        semester: semester,
        jsessionId: jsessionId,
        wmonid: wmonid,
        userId2: userId2,
      );
      _myTimetableCache[key] = result;
      return result;
    });
  }

  /// 로그아웃 시 반드시 호출해야 한다 — 다음 로그인이 다른 학생일 수 있으므로
  /// 이전 세션의 캐시가 남아있으면 안 된다.
  static void clear() {
    _studentInfoCache.clear();
    _courseCatalogCache.clear();
    _emptyCatalogAt.clear();
    _myTimetableCache.clear();
    _inFlight.clear();
    lastMyTimetable = null;
    breakCourses = null;
    homepageCookie = null;
    userId = null;
  }
}
