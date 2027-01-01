import 'package:flutter/material.dart';

import '../../services/class_schedule_parser.dart';
import '../../services/course_catalog_service.dart';
import '../../services/department_codes.dart';
import '../../services/service_factory.dart';
import '../../services/session_cache.dart';
import '../../services/student_info_service.dart';
import '../../services/syllabus_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../utils/course_type_name.dart';
import '../../utils/credit_format.dart';
import '../../widgets/pressable.dart';
import '../../widgets/app_card.dart';
import '../campus_map/models/room_building.dart';
import 'timetable_colors.dart';

/// "강의계획서" 화면(상태 7).
///
/// [SyllabusService]로 학교 강의계획서를 불러와 위쪽 정보와 절(과목마다 개수가
/// 다르고 최대 11개)을 펼침 칸으로 보여준다. 불러오기
/// 전에는 [CourseCatalogItem]에 있는 값만 보여준다. 다른 학과 전공처럼 강의계획서를
/// 찾을 방법이 없는 과목은 그 사실만 안내한다(다시 시도 없음).
class SyllabusScreen extends StatefulWidget {
  const SyllabusScreen({
    super.key,
    required this.course,
    required this.year,
    required this.semester,
    this.jsessionId,
    this.wmonid,
    this.userId2,
    this.syllabusService,
    this.studentInfoService,
  });

  final CourseCatalogItem course;
  final int year;
  final int semester;
  final String? jsessionId;
  final String? wmonid;
  final String? userId2;

  /// 테스트에서 가짜 서비스를 넣기 위한 옵션.
  final SyllabusServiceBase? syllabusService;

  /// 테스트에서 가짜 학생 정보(내 학과)를 넣기 위한 옵션.
  final StudentInfoServiceBase? studentInfoService;

  @override
  State<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends State<SyllabusScreen> {
  int? _expandedIndex = 0;

  late final SyllabusServiceBase _service;
  SyllabusDetail? _detail;
  bool _loading = false;
  String? _error;

  /// true면 다시 시도해도 결과가 같은 실패(교양선택, 세션 없음 등).
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _service = widget.syllabusService ?? ServiceFactory.syllabus();
    _load();
  }

  Future<void> _load() async {
    final jsessionId = widget.jsessionId;
    final wmonid = widget.wmonid;
    final userId2 = widget.userId2;
    if (jsessionId == null || wmonid == null || userId2 == null) {
      setState(() {
        _error = '로그인 정보가 없어 강의계획서를 불러올 수 없어요.';
        _unavailable = true;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final myDepartment = await _myDepartmentIfNeeded(userId2);
    final course = myDepartment == null
        ? widget.course
        : widget.course.withDepartment(myDepartment);
    try {
      final detail = await _service.fetchSyllabus(
        course: course,
        year: widget.year,
        semester: widget.semester,
        jsessionId: jsessionId,
        wmonid: wmonid,
        userId2: userId2,
      );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } on SyllabusUnavailableException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // 내 학과 목록에서 찾았는데 없으면 다른 학과 전공 과목이다.
        _error = myDepartment == null
            ? e.message
            : '$myDepartment 전공 목록에 없는 과목이에요.\n'
                  '다른 학과 전공 과목은 아직 강의계획서를 열 수 없어요.';
        _unavailable = true;
      });
    } catch (e) {
      debugPrint('[Syllabus] 조회 실패: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '강의계획서를 불러오지 못했어요.';
      });
    }
  }

  /// 개설학과를 모르는 전공 과목("과목 추가" 목록에서 고른 과목)이면, 로그인한
  /// 학생의 학과 이름을 돌려준다. 학생들이 주로 고르는 과목이 자기 전공이라
  /// 그 학과 전공 목록에서 먼저 찾는다. 해당 없거나 못 읽으면 null.
  ///
  /// 학생 정보는 홈에서 이미 불러와 [SessionCache]에 있으므로 보통 새 요청이 없다.
  Future<String?> _myDepartmentIfNeeded(String userId2) async {
    final course = widget.course;
    final hasDepartment = (course.department?.trim() ?? '').isNotEmpty;
    if (hasDepartment || !course.courseType.trim().startsWith('전')) {
      return null;
    }
    try {
      final info = await SessionCache.getStudentInfo(
        widget.studentInfoService ?? ServiceFactory.studentInfo(),
        userId2: userId2,
      );
      return matchDepartmentName(info.department);
    } catch (e) {
      debugPrint('[Syllabus] 내 학과 읽기 실패: $e');
      return null;
    }
  }

  /// 학년은 개설과목의 대상학년, 없으면 강의계획서의 수강대상을 쓴다.
  String _creditAndGrade(CourseCatalogItem course) {
    final raw = course.targetGrade.isNotEmpty
        ? course.targetGrade
        : _detail?.info('수강대상');
    // 개설과목 자료의 학년은 숫자만 온다("3" → "3학년").
    final grade = raw != null && int.tryParse(raw) != null ? '$raw학년' : raw;
    final credit = '${formatCredit(course.credit)}학점';
    return grade == null ? credit : '$grade, $credit';
  }

  /// 요일마다 시각과 강의실을 한 칸씩. 강의실은 강의계획서에 적힌 것을 먼저 쓰고,
  /// 어느 요일의 강의실인지 확실하지 않으면 따로 한 줄씩 적는다.
  List<_MetaCell> _meetingCells(CourseCatalogItem course) {
    final detailTime = _detail?.info('수업시간');
    final detailRoom = _detail?.info('수업장소');
    final schedule = parseRawSchedule(course.rawSchedule).isNotEmpty
        ? course.rawSchedule
        : detailTime ?? course.rawSchedule;
    String bare(String s) => s.replaceAll(RegExp(r'\s+'), '');
    final sameRoom =
        detailRoom == null || bare(detailRoom) == bare(course.room);
    final (:meetings, :unmatchedRooms) = classMeetings(
      detailRoom ?? course.room,
      schedule,
      roomSchedule: sameRoom ? null : detailTime ?? '',
    );
    return [
      // 시각을 읽지 못하면 학교가 적은 글자를 그대로 쓴다.
      if (meetings.isEmpty) _MetaCell('수업 시간', schedule),
      for (final m in meetings)
        _MetaCell(
          m.days,
          m.time,
          detail: m.room.isEmpty ? null : '강의실 ${m.room}',
        ),
      _MetaCell('강의실', unmatchedRooms.join('\n')),
    ];
  }

  List<Widget> _buildBody() {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.blue),
          ),
        ),
      ];
    }
    final error = _error;
    if (error != null) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            children: [
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSub,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!_unavailable) ...[
                const SizedBox(height: 8),
                Pressable.effect(
                  child: TextButton(
                    onPressed: _load,
                    child: const Text('다시 시도'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ];
    }
    final detail = _detail;
    if (detail == null) return const [];

    final sections = _syllabusSections(detail);
    return [
      for (var i = 0; i < sections.length; i++) ...[
        _AccordionSection(
          number: i + 1,
          title: sections[i].$1,
          entries: sections[i].$2,
          expanded: _expandedIndex == i,
          onTap: () => setState(() {
            _expandedIndex = _expandedIndex == i ? null : i;
          }),
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  /// 위쪽 정보 칸들. 가장 궁금한 수업 시간과 강의실을 한 줄씩 먼저 놓고, 나머지는 두
  /// 칸씩 놓는다. 학과는 값이 있을 때만, 정원은 내 시간표에서 온 과목(0)이
  /// 아닐 때만 보여준다.
  List<Widget> _metaRows(CourseCatalogItem course) {
    final department = course.department?.trim() ?? '';
    bool filled(_MetaCell cell) => cell.value.trim().isNotEmpty;
    final wide = _meetingCells(course).where(filled);
    final cells = [
      _MetaCell('교수', _detail?.info('담당교수') ?? course.professor),
      _MetaCell('과목 종류', courseTypeName(course.courseType)),
      if (department.isNotEmpty) _MetaCell('학과', department),
      _MetaCell('학년과 학점', _creditAndGrade(course)),
      if (course.capacity > 0) _MetaCell('정원', '${course.capacity}명'),
    ].where(filled).toList();
    final rows = <Widget>[
      for (final cell in wide) SizedBox(width: double.infinity, child: cell),
      for (var i = 0; i < cells.length; i += 2)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cells[i]),
            const SizedBox(width: 12),
            Expanded(
              child: i + 1 < cells.length
                  ? cells[i + 1]
                  : const SizedBox.shrink(),
            ),
          ],
        ),
    ];
    return [
      for (final (i, row) in rows.indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 14),
          child: row,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return AppScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppPageBar(title: '강의계획서'),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.courseName,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.96,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '과목 코드 ${course.courseCode}-${course.section}',
                    style: const TextStyle(
                      color: AppColors.textSub,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  20 + MediaQuery.of(context).padding.bottom,
                ),
                children: [
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: _metaRows(course)),
                  ),
                  const SizedBox(height: 12),
                  ..._buildBody(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 펼친 칸 안의 한 줄 묶음. 주별 수업계획이면 [label]이 "1주차", 평가방법이면
/// [trailing]이 "20%"다.
class _Entry {
  const _Entry({
    this.label,
    this.title,
    this.trailing,
    this.text,
    this.fields = const [],
  });

  final String? label;
  final String? title;
  final String? trailing;
  final String? text;

  /// "저자 | 김교수"처럼 이름과 값을 나란히 쓰는 줄.
  final List<SyllabusInfo> fields;
}

/// 수업방법 하나, 교재 한 권, 과제 하나. 이름을 굵게 쓰고 저자, 출판사, 제출일은 칸 이름과 함께
/// 아래에 한 줄씩 쓴다.
_Entry _recordEntry(List<SyllabusInfo> record) {
  bool isTitle(String label) =>
      RegExp(r'(교재명|도서명|과제명|자료명|제목|^방법$)').hasMatch(label);
  const names = {
    '출판년도': '출판연도',
    '제출일자': '제출일',
    '피드백일자': '피드백',
    '참고자료': '참고 자료',
  };
  final title = record.where((f) => isTitle(f.label)).firstOrNull;
  final kind = record.where((f) => f.label == '구분').firstOrNull;
  // 수업방법의 설명은 칸 이름 없이 이름 아래에 문장으로 쓴다.
  final description = record.where((f) => f.label == '설명').firstOrNull;
  return _Entry(
    label: kind?.value,
    // "강의(lecture)"의 영어 풀이는 뺀다. "문제중심학습(PBL)"은 그대로 둔다.
    title: title?.value.replaceAll(RegExp(r'\s*\([a-z][a-z \-]*\)'), ''),
    text: description?.value,
    fields: [
      for (final f in record)
        if (f != title && f != kind && f != description)
          (label: names[f.label] ?? f.label, value: f.value),
    ],
  );
}

/// 강의계획서에 있는 절을 순서대로 모두(최대 [_maxSections]개) 옮긴다.
/// 과목마다 절 개수가 다르다(예: 6·8·9번이 없는 과목). 같은 번호의 세부 절
/// ("3-1) 핵심역량", "3-2) 전공역량")은 한 칸으로 합쳐 학교 번호(1~11번)와 칸
/// 개수를 맞춘다. 제목은 실제 절 제목에서 번호를 뺀 것이고(가장 긴 것이 "교재
/// 및 참고자료(독서물 포함)" 17자), 번호는 화면에서 1부터 다시 매긴다. 내용이
/// 없으면 "내용 없음".
List<(String, List<_Entry>)> _syllabusSections(SyllabusDetail detail) {
  String titleOf(SyllabusSection s) =>
      s.title.replaceFirst(RegExp(r'^\d+(-\d+\))?[.)]?\s*'), '');

  String? orNull(String text) => text.trim().isEmpty ? null : text;

  /// 내용의 첫 줄이 주제와 똑같으면 그 줄을 뺀다(두 번 적은 강의계획서가 있다).
  String withoutTopic(SyllabusWeek w) {
    final lines = w.content.split('\n');
    return lines.first.trim() == w.topic.trim()
        ? lines.skip(1).join('\n')
        : w.content;
  }

  List<_Entry> entriesOf(SyllabusSection s) {
    final entries = [
      for (final c in s.competencies ?? const <SyllabusCompetency>[])
        _Entry(title: c.name, trailing: c.ratio, text: orNull(c.goal)),
      for (final w in s.weeks ?? const <SyllabusWeek>[])
        _Entry(
          label: '${w.week}주차',
          title: orNull(w.topic),
          text: orNull(withoutTopic(w)),
        ),
      for (final e in s.evaluations ?? const <SyllabusEvaluation>[])
        // 반영비율 0%인 평가요소는 실제로 쓰지 않으므로 뺀다.
        if ((double.tryParse(e.ratio.replaceAll('%', '')) ?? 1) != 0)
          _Entry(
            title: e.name.replaceAll(RegExp(r'\s*\(루브릭\s*평가 포함\)'), ''),
            trailing: e.ratio,
            text: orNull(e.detail),
          ),
      for (final record in s.records ?? const <List<SyllabusInfo>>[])
        _recordEntry(record),
    ];
    if (entries.isNotEmpty) return entries;
    final hasTable = s.evaluations != null;
    return [_Entry(text: (hasTable ? null : orNull(s.bodyText)) ?? '내용 없음')];
  }

  // 맨 앞 번호("3-1)"이면 3)가 같은 절끼리 묶는다.
  final groups = <List<SyllabusSection>>[];
  String? lastNumber;
  for (final s in detail.sections) {
    final number = RegExp(r'^\d+').firstMatch(s.title)?.group(0);
    if (number != null && number == lastNumber) {
      groups.last.add(s);
    } else {
      groups.add([s]);
    }
    lastNumber = number;
  }

  return [
    for (final group in groups.take(_maxSections))
      (
        titleOf(group.first),
        [
          for (final (i, s) in group.indexed) ...[
            // 세부 절이 여럿이면 둘째부터 세부 제목을 붙여 이어 쓴다.
            if (i > 0) _Entry(label: titleOf(s)),
            ...entriesOf(s),
          ],
        ],
      ),
  ];
}

/// 강의계획서 절은 최대 11개(1~11번)다.
const _maxSections = 11;

class _MetaCell extends StatelessWidget {
  const _MetaCell(this.label, this.value, {this.detail});

  final String label;
  final String value;

  /// 값 아래에 한 줄 더 적는 글(요일별 강의실).
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSub,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
        if (detail case final detail?)
          Text(
            detail,
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
      ],
    );
  }
}

class _AccordionSection extends StatelessWidget {
  const _AccordionSection({
    required this.number,
    required this.title,
    required this.entries,
    required this.expanded,
    required this.onTap,
  });

  final int number;
  final String title;
  final List<_Entry> entries;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      pressedScale: 0.98,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: UiColors.card,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: expanded ? AppColors.blue : Colors.white,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '$number',
                    style: TextStyle(
                      color: expanded ? Colors.white : AppColors.blueText,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.28,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  color: AppColors.textSub,
                  size: 19,
                ),
              ],
            ),
            if (expanded) ...[
              const SizedBox(height: 14),
              for (final (i, entry) in entries.indexed) ...[
                if (i > 0) SizedBox(height: entry.label == null ? 14 : 20),
                _EntryView(entry),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _EntryView extends StatelessWidget {
  const _EntryView(this.entry);

  final _Entry entry;

  static const _titleStyle = TextStyle(
    color: UiColors.ink,
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.45,
  );

  @override
  Widget build(BuildContext context) {
    final label = entry.label;
    final title = entry.title;
    final trailing = entry.trailing;
    final text = entry.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Text(
            label,
            style: const TextStyle(
              color: UiColors.blueText,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.45,
            ),
          ),
        if (title != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(title, style: _titleStyle)),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                Text(trailing, style: _titleStyle),
              ],
            ],
          ),
        if (text != null)
          Text(
            text,
            style: const TextStyle(
              color: SyllabusColors.bodyText,
              fontSize: 14.5,
              height: 1.55,
            ),
          ),
        for (final field in entry.fields)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  // 큰 글자에서도 "참고 자료"가 한 줄에 들어간다.
                  width: MediaQuery.textScalerOf(context).scale(70),
                  child: Text(
                    field.label,
                    style: const TextStyle(
                      color: UiColors.sub,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    field.value,
                    style: const TextStyle(
                      color: UiColors.ink,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
