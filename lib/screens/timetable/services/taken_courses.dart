import '../../../services/course_catalog_service.dart';
import '../../graduation/models/graduation_credit.dart';

/// 졸업 학점 자료(이수구분표)에서 이미 들은 과목을 찾는다. "시간표 만들기"와
/// 자동 생성에서 그 과목을 담지 못하게 막는 데 쓴다(사용자 요청, 2027-01-01).
///
/// 자료가 없거나 확실하지 않으면 막지 않는다.
class TakenCourses {
  const TakenCourses(this._records);

  /// 자료를 못 받았을 때. 아무 과목도 막지 않는다.
  static const none = TakenCourses([]);

  factory TakenCourses.fromSummary(GraduationCreditSummary summary) =>
      TakenCourses([
        for (final category in summary.categories) ...category.courses,
      ]);

  final List<GraduationCourseRecord> _records;

  /// [item]을 [year]년 [semester]학기보다 앞서 듣고 학점을 받았으면 그 기록.
  /// 여러 번 들어도 되는 과목이면 null.
  GraduationCourseRecord? find(
    CourseCatalogItem item, {
    required int year,
    required int semester,
  }) {
    if (_isRepeatable(item.courseName)) return null;
    final passed = [
      for (final r in _records)
        if (_isSameCourse(r, item) &&
            _isPassed(r.grade) &&
            _isBefore(r.semester, year, semester))
          r,
    ];
    // 이미 두 학기 이상 학점을 받은 과목은 여러 번 듣는 과목이다.
    if (passed.map((r) => r.semester).toSet().length > 1) return null;
    return passed.firstOrNull;
  }

  /// [items]에서 이미 들은 과목을 뺀 목록. 자동 생성의 후보로 쓴다.
  List<CourseCatalogItem> without(
    List<CourseCatalogItem> items, {
    required int year,
    required int semester,
  }) => [
    for (final item in items)
      if (find(item, year: year, semester: semester) == null) item,
  ];

  /// 과목코드로 비교한다. 코드가 없는 예전 저장 자료만 과목명으로 비교한다.
  static bool _isSameCourse(GraduationCourseRecord r, CourseCatalogItem item) =>
      r.code.isNotEmpty
      ? r.code == item.courseCode
      : _squash(r.name) == _squash(item.courseName);

  static String _squash(String s) => s.replaceAll(RegExp(r'\s+'), '');

  /// 학점을 받은 성적인지. F와 아직 성적이 없는 과목은 아니다. 처음 보는 표기도
  /// 막지 않는 쪽으로 둔다.
  static bool _isPassed(String grade) =>
      RegExp(r'^([A-D][+\-0]?|P|S)$').hasMatch(grade.trim().toUpperCase());

  /// 학교 자료에는 여러 번 들을 수 있는지가 없어 과목명으로 가린다.
  static bool _isRepeatable(String name) =>
      const ['채플', '현장실습', '사회봉사'].any(name.contains);

  /// "2024-1" 같은 이수학기가 [year]년 [semester]학기보다 앞인지. 계절학기처럼
  /// 숫자가 아닌 학기는 해가 지났을 때만 앞으로 본다.
  static bool _isBefore(String taken, int year, int semester) {
    final parts = taken.split('-');
    final takenYear = int.tryParse(parts.first);
    if (takenYear == null) return false;
    if (takenYear != year) return takenYear < year;
    final takenSemester = int.tryParse(parts.last);
    return takenSemester != null && takenSemester < semester;
  }
}
