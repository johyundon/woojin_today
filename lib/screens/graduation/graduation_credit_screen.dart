import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../utils/course_type_name.dart';
import '../../utils/text_scale.dart';
import '../../widgets/mascot_sticker.dart';
import '../../widgets/pressable.dart';
import '../../widgets/app_card.dart';
import '../../services/graduation_credit_service.dart';
import 'models/graduation_credit.dart';

/// 배지 바탕.
const Color _badgeBackground = AppColors.blueSoft;

/// 도넛과 졸업평점 줄 사이 점선.
const Color _dashedLine = AppColors.checkLine;

/// "졸업학점" 화면.
///
/// 맨 위에 남은 학점을 크게 쓰고, 그 아래에 카드가 쌓인다. 숫자와 과목은 학교 "이수구분표"([GraduationCreditService])에서
/// 읽은 실제 값이고, 응답에 없는 칸은 숨긴다.
class GraduationCreditScreen extends StatefulWidget {
  const GraduationCreditScreen({super.key, this.userId2, this.service});

  /// 포털 로그인으로 얻은 본인 SSO uid. 없으면 조회하지 않고 안내만 보여준다.
  final String? userId2;

  /// 테스트에서 가짜 서비스를 넣을 때 쓴다. 없으면 실제 서비스.
  final GraduationCreditServiceBase? service;

  /// 칩에 보여줄 묶음 — 주전공 → 복수전공 → 교양 순서. 학교 이수구분(전필·전선,
  /// 교필·교선 등)의 학점·기준·과목을 묶음별로 더한다. 복수전공은 기준도 과목도
  /// 없으면(복수전공을 안 하는 학생) 뺀다. 어느 묶음에도 없는 구분(예: 일선)은
  /// 칩으로 보여주지 않는다(총 이수학점에는 들어 있다).
  static List<GraduationCreditCategory> groupCategories(
    List<GraduationCreditCategory> categories,
  ) {
    GraduationCreditCategory merge(
      String label,
      bool Function(String label) belongs,
    ) {
      final members = [
        for (final c in categories)
          if (belongs(c.label)) c,
      ];
      final requireds = [
        for (final c in members)
          if (c.required != null) c.required!,
      ];
      return GraduationCreditCategory(
        label: label,
        earned: members.fold(0, (sum, c) => sum + c.earned),
        required: requireds.isEmpty
            ? null
            : requireds.fold<int>(0, (sum, r) => sum + r),
        courses: [
          for (final c in members)
            for (final r in c.courses)
              // 예전에 저장해 둔 값엔 세부 이수영역이 없어 학교 구분 이름으로 채운다.
              r.area.isNotEmpty
                  ? r
                  : GraduationCourseRecord(
                      name: r.name,
                      semester: r.semester,
                      credit: r.credit,
                      grade: r.grade,
                      area: c.label,
                    ),
        ],
      );
    }

    final major = merge('주전공', (l) => const {'전기', '전필', '전선'}.contains(l));
    final doubleMajor = merge('복수전공', (l) => l.startsWith('복'));
    final liberal = merge('교양', (l) => const {'교필', '교선', '기초'}.contains(l));
    return [
      major,
      if ((doubleMajor.required ?? 0) > 0 ||
          doubleMajor.earned > 0 ||
          doubleMajor.courses.isNotEmpty)
        doubleMajor,
      liberal,
    ];
  }

  @override
  State<GraduationCreditScreen> createState() => _GraduationCreditScreenState();
}

class _GraduationCreditScreenState extends State<GraduationCreditScreen> {
  // 칩을 누르면 바텀시트가 아니라, 화면 전체를 어둡게 깔고 그 위에 상세
  // 카드가 화면 가운데에 뜨는 형태다.
  GraduationCreditCategory? _selected;

  late final GraduationCreditServiceBase _service =
      widget.service ?? GraduationCreditService();
  GraduationCreditSummary? _summary;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [forceRefresh]가 false면 7일 안에 저장해 둔 값을 쓴다. 이미 화면에 값이
  /// 있을 때 새로고침이 실패하면 값은 그대로 두고 알림만 띄운다.
  Future<void> _load({bool forceRefresh = false}) async {
    final userId2 = widget.userId2;
    if (userId2 == null || userId2.isEmpty) {
      setState(() => _error = '로그인 정보가 없어 졸업학점을 불러올 수 없어요.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await _service.fetchSummary(
        userId2: userId2,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } on GraduationCreditException catch (e) {
      if (!mounted) return;
      final message = switch (e) {
        GraduationCreditNetworkException() => '인터넷 연결을 확인해 주세요.',
        GraduationCreditServerException() =>
          '학교 서버가 응답하지 않아요. 잠시 후 다시 시도해 주세요.',
        GraduationCreditParseException() => '학교에서 받은 학점 기록을 읽지 못했어요.',
      };
      setState(() {
        _loading = false;
        if (_summary == null) _error = message;
      });
      if (_summary != null) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  void _openDetail(GraduationCreditCategory category) {
    if (category.courses.isEmpty) return;
    setState(() => _selected = category);
  }

  void _closeDetail() => setState(() => _selected = null);

  @override
  Widget build(BuildContext context) {
    // 과목 상세가 떠 있으면 휴대폰의 뒤로가기는 화면이 아니라 상세를 닫는다.
    return PopScope(
      canPop: _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeDetail();
      },
      child: _buildScreen(context),
    );
  }

  Widget _buildScreen(BuildContext context) {
    final summary = _summary;
    final selected = _selected;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AppScaffold(
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: AppColors.blue,
              backgroundColor: Colors.white,
              onRefresh: () => _load(forceRefresh: true),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _Header(title: _title(summary))),

                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        24,
                        16,
                        32 + bottomInset,
                      ),

                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: summary == null || _isEmpty(summary)
                            ? [
                                _StatusCard(
                                  loading: _loading,
                                  message:
                                      _error ??
                                      (summary == null
                                          ? null
                                          : '학교에 등록된 학점이 아직 없어요.'),
                                  onRetry: () => _load(forceRefresh: true),
                                ),
                              ]
                            : _content(summary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (selected != null) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closeDetail,
                child: Container(color: Colors.black.withValues(alpha: 0.6)),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _CourseDetailCard(category: selected),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 남은 학점을 알면 "졸업까지 N학점 남았어요", 모르면 "졸업학점".
  static String _title(GraduationCreditSummary? summary) {
    if (summary == null || _isEmpty(summary)) return '졸업학점';
    final totalRequired = summary.totalRequired;
    if (totalRequired == null) return '졸업학점\n현황이에요';
    final remaining = math.max(0, totalRequired - _totalEarned(summary));
    return remaining == 0 ? '졸업학점을\n모두 채웠어요' : '졸업까지\n$remaining학점 남았어요';
  }

  static int _totalEarned(GraduationCreditSummary summary) =>
      summary.totalEarned ??
      summary.categories.fold<int>(0, (sum, c) => sum + c.earned);

  static bool _isEmpty(GraduationCreditSummary s) =>
      s.categories.isEmpty && s.totalEarned == null;

  List<Widget> _content(GraduationCreditSummary summary) {
    final groups = GraduationCreditScreen.groupCategories(summary.categories);
    // 이수구분(교필·교선·전필·전선)과 교양영역을 한 카드에 줄을 나눠 보여준다.
    final kinds = [
      for (final label in const ['교필', '교선', '전필', '전선'])
        for (final c in summary.categories)
          if (c.label == label)
            GraduationAreaProgress(
              label: c.label,
              earned: c.earned,
              required: c.required,
            ),
    ];

    return [
      _SummaryCard(
        totalRequired: summary.totalRequired,
        totalEarned: _totalEarned(summary),
        gpa: summary.gpa,
        gpaMinimum: summary.gpaMinimum,
      ),
      const SizedBox(height: 12),
      // v7 디자인(11-2 졸업학점): 주전공 · 복수전공 · 교양 칩이 한 줄을 고르게 나눠 쓴다.
      SizedBox(
        height: 108 + extraTextHeight(context, 66),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, group) in groups.indexed) ...[
              if (index > 0) const SizedBox(width: 10),
              Expanded(
                child: _CategoryChip(category: group, onTap: _openDetail),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (kinds.isNotEmpty || summary.areas.isNotEmpty) ...[
        _AreaProgressCard(
          title: '영역별로 들은 학점',
          rows: [
            if (kinds.isNotEmpty) ('과목 종류', kinds),
            if (summary.areas.isNotEmpty) ('교양 영역', summary.areas),
          ],
        ),
        const SizedBox(height: 12),
      ],
      _GraduationRuleNotice(rules: summary.rules),
    ];
  }
}

/// 흰 카드 공통 모양(v7: 둥글기 16, 옅은 그림자).
BoxDecoration _cardDecoration() => appCardBox();

/// 불러오는 중 / 실패(다시 시도) / 표시할 값 없음을 보여주는 흰 카드.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.loading,
    required this.message,
    required this.onRetry,
  });

  final bool loading;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: _cardDecoration(),
      child: loading || message == null
          ? const Column(
              children: [
                CircularProgressIndicator(color: AppColors.blue),
                SizedBox(height: 16),
                Text(
                  '학교에서 학점 기록을 불러오고 있어요',
                  style: TextStyle(color: AppColors.textSub, fontSize: 13),
                ),
              ],
            )
          : Column(
              children: [
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textStrong,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Pressable.effect(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.ink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onRetry,
                    child: const Text(
                      '다시 시도',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 맨 위: 뒤로가기, 큰 제목, 오른쪽의 우진이.
class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          right: 14,
          top: 20,
          child: IgnorePointer(child: MascotSticker(width: 110, angle: 0.1)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppPageBar(title: ''),
            Padding(
              // 오른쪽 마스코트와 겹치지 않게 비워 둔다.
              padding: const EdgeInsets.fromLTRB(24, 14, 120, 0),
              // 글자를 키워도 두 줄을 지키게, 폭을 넘으면 줄인다.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(title, style: headlineStyle),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 상세 카드에서 쓰는 값 색 규칙 — 이수 학점이 0이면 회색, 아니면 진한 글자색.
Color _categoryValueColor(GraduationCreditCategory category) =>
    category.earned == 0 ? AppColors.textMuted : AppColors.inkDark;

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.totalRequired,
    required this.totalEarned,
    required this.gpa,
    required this.gpaMinimum,
  });

  /// 졸업학점 기준. 학교 표에 없으면 null(비율·기준을 숨긴다).
  final int? totalRequired;
  final int totalEarned;
  final double? gpa;
  final double? gpaMinimum;

  @override
  Widget build(BuildContext context) {
    final totalRequired = this.totalRequired;
    final ratio = totalRequired == null || totalRequired == 0
        ? 0.0
        : totalEarned / totalRequired;
    final gpa = this.gpa;
    final gpaMinimum = this.gpaMinimum;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 18),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          SizedBox(
            width: 176,
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(176, 176),
                  painter: _DonutPainter(ratio: ratio.clamp(0.0, 1.0)),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '지금까지 들은 학점',
                      style: TextStyle(
                        color: AppColors.textSub,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$totalEarned',
                            style: const TextStyle(
                              color: AppColors.blueText,
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.5,
                            ),
                          ),
                          if (totalRequired != null)
                            TextSpan(
                              text: '/$totalRequired',
                              style: const TextStyle(
                                color: AppColors.textSub,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (totalRequired != null) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.blueSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${(ratio * 100).round()}%',
                          style: const TextStyle(
                            color: AppColors.blueText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (gpa != null) ...[
            const SizedBox(height: 14),
            CustomPaint(
              size: const Size(double.infinity, 1),
              painter: _DashedLinePainter(),
            ),
            const SizedBox(height: 11),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                const Text(
                  '내 평점',
                  style: TextStyle(
                    color: AppColors.textBody,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  gpa.toStringAsFixed(2),
                  style: const TextStyle(
                    color: AppColors.blueText,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.51,
                  ),
                ),
                if (gpaMinimum != null) ...[
                  Text(
                    '졸업 기준 ${gpaMinimum.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: AppColors.textSub,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _badgeBackground,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      gpa >= gpaMinimum ? '기준을 넘었어요' : '기준보다 낮아요',
                      style: const TextStyle(
                        color: AppColors.inkDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 도넛 링(총 이수학점 진행률)을 그리는 페인터. 옅은 파란 트랙 위에 끝이
/// 둥근 파란 호를 12시 방향부터 시계방향으로 그린다.
class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.ratio});

  final double ratio;
  static const double _strokeWidth = 11;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - _strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = AppColors.blueSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (ratio <= 0) return;

    final progressPaint = Paint()
      ..color = AppColors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * ratio,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.ratio != ratio;
}

/// 요약 카드의 도넛과 평점 줄 사이를 가르는 연한 점선.
class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _dashedLine
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => false;
}

/// 묶음 칩 하나("주전공 27/60 · 9과목"). 누르면 그 묶음에서 들은 과목 목록을
/// 화면 위에 오버레이 카드로 보여준다(과목이 없으면 — 예: 복수전공 0과목 —
/// 열지 않는다).
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.onTap});

  final GraduationCreditCategory category;
  final ValueChanged<GraduationCreditCategory> onTap;

  @override
  Widget build(BuildContext context) {
    final faded = AppColors.textStrong.withValues(alpha: 0.65);

    return Pressable(
      onTap: () => onTap(category),
      enabled: category.courses.isNotEmpty,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              category.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textStrong.withValues(alpha: 0.6),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${category.earned}',
                      style: const TextStyle(
                        color: AppColors.inkDark,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.88,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Text(
              '${category.courseCount}과목',
              style: TextStyle(
                color: faded,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 칩을 누르면 뜨는 상세 카드 — 바텀시트가 아니라 화면 가운데에 떠 있는
/// 오버레이 카드다. 과목 행 사이엔 구분선 없이 여백만 둔다.
///
/// 제목 아래에 세부 이수영역(교필·교선4균형·전선 등)과 이수학기로 과목을 거르는
/// 필터 줄이 있다. 고를 값이 두 가지 이상일 때만 그 줄을 보여준다.
class _CourseDetailCard extends StatefulWidget {
  const _CourseDetailCard({required this.category});

  final GraduationCreditCategory category;

  @override
  State<_CourseDetailCard> createState() => _CourseDetailCardState();
}

class _CourseDetailCardState extends State<_CourseDetailCard> {
  /// null이면 전체.
  String? _area;
  String? _semester;

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final restText = category.required == null
        ? '학점'
        : '/${category.required}학점';
    final valueColor = _categoryValueColor(category);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;

    final areas = {for (final c in category.courses) c.area}.toList();
    final semesters = {for (final c in category.courses) c.semester}.toList()
      ..sort();
    final courses = [
      for (final c in category.courses)
        if ((_area == null || c.area == _area) &&
            (_semester == null || c.semester == _semester))
          c,
    ];
    final filtered = _area != null || _semester != null;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                category.label,
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  children: [
                    TextSpan(
                      text: '${category.earned}',
                      style: TextStyle(color: valueColor),
                    ),
                    TextSpan(text: '$restText · ${category.courseCount}과목'),
                  ],
                ),
              ),
            ],
          ),
          if (areas.length > 1) ...[
            const SizedBox(height: 12),
            _FilterRow(
              allLabel: '전체 영역',
              options: areas,
              selected: _area,
              onSelected: (v) => setState(() => _area = v),
            ),
          ],
          if (semesters.length > 1) ...[
            const SizedBox(height: 8),
            _FilterRow(
              allLabel: '전체 학기',
              options: semesters,
              selected: _semester,
              onSelected: (v) => setState(() => _semester = v),
            ),
          ],
          if (filtered) ...[
            const SizedBox(height: 10),
            Text(
              '${courses.length}과목 · '
              '${courses.fold<int>(0, (sum, c) => sum + c.credit)}학점',
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Flexible(
            child: courses.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '조건에 맞는 과목이 없어요',
                      style: TextStyle(color: AppColors.textSub, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: courses.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final course = courses[index];
                      return Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  course.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.textStrong,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (course.area.isNotEmpty)
                                      courseTypeName(course.area),
                                    course.semester,
                                    '${course.credit}학점',
                                  ].join(' · '),
                                  style: const TextStyle(
                                    color: AppColors.textSub,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // 이번 학기 수강 중인 과목은 성적 칸이 비어 있다.
                          Text(
                            course.grade.isEmpty ? '수강 중' : course.grade,
                            style: TextStyle(
                              color: course.grade.isEmpty
                                  ? AppColors.textMuted
                                  : AppColors.blueText,
                              fontSize: course.grade.isEmpty ? 12 : 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 상세 카드의 필터 한 줄 — "전체" 칩 뒤에 고를 값 칩이 가로로 늘어서고, 넘치면
/// 옆으로 민다. 고른 칩은 파란 바탕에 흰 글자.
class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.allLabel,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String allLabel;
  final List<String> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, String? value) {
      final on = selected == value;
      return Pressable(
        onTap: () => onSelected(value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: on ? AppColors.blue : AppColors.fill,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: on ? Colors.white : AppColors.textSub,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip(allLabel, null),
          for (final o in options) ...[
            const SizedBox(width: 6),
            chip(courseTypeName(o), o),
          ],
        ],
      ),
    );
  }
}

/// "영역별로 들은 학점" — 이수구분(교필·교선·전필·전선) 줄과 교양영역 줄에 칸을
/// 늘어놓고, 넘치면 줄마다 옆으로 민다. 칸에는 "들은/기준" 학점만 보여주고, 기준을 채우면
/// 회색, 모자라면 진한 글자로 쓴다.
class _AreaProgressCard extends StatelessWidget {
  const _AreaProgressCard({required this.title, required this.rows});

  final String title;

  /// (줄 제목, 칸들). 줄 제목이 null이면 제목 없이 칸만 보여준다.
  final List<(String?, List<GraduationAreaProgress>)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(0, 18, 0, 16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
          ),
          for (final (rowTitle, items) in rows) ...[
            const SizedBox(height: 14),
            if (rowTitle != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  rowTitle,
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  for (final (i, item) in items.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    SizedBox(width: 64, child: _AreaTile(area: item)),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({required this.area});

  final GraduationAreaProgress area;

  @override
  Widget build(BuildContext context) {
    // 학교 표의 영역 이름은 "1"~"9", "A"처럼 짧아서 숫자만 "N영역"으로 늘린다.
    final label = RegExp(r'^\d+$').hasMatch(area.label)
        ? '${area.label}영역'
        : courseTypeName(area.label);
    final required = area.required;
    final done = required != null && area.earned >= required;

    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              color: AppColors.textSub,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.fill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              required == null ? '${area.earned}' : '${area.earned}/$required',
              style: TextStyle(
                color: done ? AppColors.textMuted : AppColors.textStrong,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.45,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 학교 이수구분표 아래의 안내문(① ② ③ …)을 그대로 보여주고, 숫자가 어디서
/// 왔는지 짧게 덧붙인다.
class _GraduationRuleNotice extends StatelessWidget {
  const _GraduationRuleNotice({required this.rules});

  final List<String> rules;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (rules.isNotEmpty) ...[
            Text(
              rules.join('\n'),
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 10),
          ],
          const Text(
            '학교의 학점 기록(이수구분표) 기준이에요. 들은 학점에는 이번 학기 수강 중인 과목도 '
            '들어 있어요. 졸업할 수 있는지는 학사정보시스템에서 확인해 주세요.',
            style: TextStyle(
              color: AppColors.textSub,
              fontSize: 13,
              height: 1.5,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}
