import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/graduation_credit_service.dart';
import '../services/student_info_service.dart';
import '../theme/ui_colors.dart';
import '../utils/wide_layout.dart';
import '../widgets/app_card.dart';
import '../widgets/field_row.dart';
import '../widgets/pressable.dart';
import 'graduation/graduation_credit_screen.dart';
import 'graduation/models/graduation_credit.dart';
import 'home/widgets/home_bottom_nav.dart';
import 'home/widgets/home_top_icon_button.dart';
import 'search/app_features.dart';

/// "나" 화면. 졸업까지 남은 학점을 크게 보여주고, 그 아래에 다른 탭에 없는 기능과
/// 내 정보, 이용약관·로그아웃을 한 줄씩 둔다. 기능을 여는 동작은 검색 화면과 같은
/// [AppFeatures]를 쓴다.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({
    this.userId2,
    this.onTabTap,
    this.student,
    this.onMyInfo,
    this.onTerms,
    this.onLogout,
    this.onSearch,
    this.creditService,
    super.key,
  });

  /// 하단 탭 바의 다른 탭으로 가는 동작. 홈 화면이 쓰는 핸들러를 그대로 받는다.
  final ValueChanged<int>? onTabTap;

  /// 포털 로그인으로 얻은 본인 SSO uid. "지도교수 상담"과 졸업학점 조회에 써야
  /// 해서 홈 화면에서 그대로 전달받는다.
  final String? userId2;

  /// 홈이 받아 온 내 정보. 아직 못 받았으면 값이 null이다.
  final ValueListenable<StudentInfoResponse?>? student;

  final VoidCallback? onMyInfo;
  final VoidCallback? onTerms;
  final VoidCallback? onLogout;
  final VoidCallback? onSearch;

  /// 테스트용. 졸업학점을 읽는 서비스를 가짜로 바꾼다.
  final GraduationCreditServiceBase? creditService;

  /// 졸업학점을 못 받았을 때, 이만큼 지나기 전에는 화면을 다시 열어도 학교에
  /// 또 묻지 않는다.
  static const creditRetryAfter = Duration(minutes: 10);

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  /// 마지막으로 못 받은 사람과 시각.
  static (String, DateTime)? _failed;

  GraduationCreditSummary? _credit;

  @override
  void initState() {
    super.initState();
    _loadCredit();
  }

  /// 7일 안에 저장해 둔 값이 있으면 그것을 쓴다([GraduationCreditService]). 못
  /// 받으면 조용히 두고, 졸업학점 화면에서 이유를 보여준다.
  Future<void> _loadCredit() async {
    final userId2 = widget.userId2;
    if (userId2 == null || userId2.isEmpty) return;
    final failed = _failed;
    if (failed != null &&
        failed.$1 == userId2 &&
        DateTime.now().difference(failed.$2) <
            CollectionScreen.creditRetryAfter) {
      return;
    }
    try {
      final credit = await (widget.creditService ?? GraduationCreditService())
          .fetchSummary(userId2: userId2);
      _failed = null;
      if (mounted) setState(() => _credit = credit);
    } catch (e) {
      debugPrint('[Me] 졸업학점 조회 실패: $e');
      _failed = (userId2, DateTime.now());
    }
  }

  /// 하단 탭 바. 나 탭은 이미 이 화면이라 아무것도 하지 않는다. 다른 탭은 홈이
  /// 넘겨준 [CollectionScreen.onTabTap]이 그 탭 화면으로 바꿔 준다(오늘 탭은 홈으로
  /// 돌아감). 콜백이 없으면 오늘 탭만 이전 화면으로 돌아간다.
  void _onTabTap(int index) {
    if (index == HomeTab.me) return;
    final callback = widget.onTabTap;
    if (callback != null) {
      callback(index);
    } else if (index == HomeTab.today) {
      Navigator.of(context).pop();
    }
  }

  void _open(AppFeature feature) => feature.openAndRecord(
    context,
    FeatureLinks(userId2: widget.userId2, onTabTap: widget.onTabTap),
  );

  static final _features = [
    (AppFeatures.graduationCredit, UiColors.lilac),
    (AppFeatures.departmentRank, UiColors.sky),
    (AppFeatures.mileage, UiColors.butter),
    if (AppFeatures.advisorReady) (AppFeatures.advisor, UiColors.pink),
    (AppFeatures.campusMap, UiColors.aqua),
    (AppFeatures.weather, UiColors.sky),
    (AppFeatures.notice, UiColors.lavender),
    if (AppFeatures.fileShareReady) (AppFeatures.fileShare, UiColors.butter),
  ];

  List<Widget> get _rows => [
    for (final (feature, field) in _features)
      FieldRow(
        leading: FieldBubble.icon(field: field, icon: feature.icon),
        title: feature.label,
        subtitle: feature.description,
        trailing: _chevron,
        onTap: () => _open(feature),
      ),
    _MyInfoRow(
      key: const ValueKey('my-info-card'),
      student: widget.student,
      onTap: () => widget.onMyInfo?.call(),
    ),
  ];

  static const _chevron = Icon(
    Icons.chevron_right_rounded,
    color: UiColors.navOff,
  );

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    // 밝은 바탕이라 상태 표시줄 글자(시계·배터리)를 어둡게 그린다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.page,
        bottomNavigationBar: HomeBottomNav(
          selectedIndex: HomeTab.me,
          onTap: _onTabTap,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CreditHero(
                credit: _credit,
                onTap: () => _open(AppFeatures.graduationCredit),
                onSearch: () => widget.onSearch?.call(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_credit case final credit?) _AreaBars(credit: credit),
                    // 넓은 화면(펼친 듀오 등)에서는 두 줄로 나란히 둔다.
                    if (isWideLayout(context))
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              children: rows.sublist(0, rows.length ~/ 2),
                            ),
                          ),
                          const SizedBox(width: 28),
                          Expanded(
                            child: Column(
                              children: rows.sublist(rows.length ~/ 2),
                            ),
                          ),
                        ],
                      )
                    else
                      ...rows,
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _TextLink(
                          label: '이용약관',
                          onTap: () => widget.onTerms?.call(),
                        ),
                        _TextLink(
                          label: '로그아웃',
                          onTap: () => widget.onLogout?.call(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int _earnedOf(GraduationCreditSummary credit) =>
    credit.totalEarned ??
    credit.categories.fold<int>(0, (sum, c) => sum + c.earned);

/// 맨 위 연보라 칸: 졸업까지 남은 학점과 동그란 그래프. 아직 못 받았으면 그래프
/// 없이 "나"만 보여준다.
class _CreditHero extends StatelessWidget {
  const _CreditHero({
    required this.credit,
    required this.onTap,
    required this.onSearch,
  });

  final GraduationCreditSummary? credit;
  final VoidCallback onTap;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    const field = UiColors.lilac;
    final credit = this.credit;
    final earned = credit == null ? 0 : _earnedOf(credit);
    final required = credit?.totalRequired;
    final headline = credit == null
        ? '졸업까지\n몇 학점?'
        : required == null
        ? '지금까지\n$earned학점 들었어요'
        : earned >= required
        ? '졸업학점을\n모두 채웠어요'
        : '졸업까지\n${required - earned}학점';
    return Container(
      padding: EdgeInsets.fromLTRB(
        22,
        MediaQuery.paddingOf(context).top + 2,
        10,
        26,
      ),
      decoration: BoxDecoration(
        color: field.color,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '나',
                  style: pageTitleStyle.copyWith(color: field.text),
                ),
              ),
              HomeV7IconButton(
                icon: HomeV7IconButton.searchIcon,
                semanticLabel: '검색',
                color: field.text,
                onTap: onSearch,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Pressable(
            onTap: onTap,
            child: Container(
              color: Colors.transparent,
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          headline,
                          style: headlineStyle.copyWith(color: field.text),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          credit == null ? '눌러서 졸업학점을 봐요' : '눌러서 자세히 봐요',
                          style: TextStyle(
                            color: field.text,
                            fontSize: 15,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _CreditRing(
                    earned: credit == null ? null : earned,
                    required: required,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditRing extends StatelessWidget {
  const _CreditRing({required this.earned, required this.required});

  /// 아직 모르면 null. 빈 고리만 그린다.
  final int? earned;
  final int? required;

  @override
  Widget build(BuildContext context) {
    final earned = this.earned;
    final required = this.required;
    final ratio = earned == null || required == null || required == 0
        ? 0.0
        : (earned / required).clamp(0.0, 1.0);
    return CustomPaint(
      painter: _RingPainter(ratio),
      child: SizedBox(
        width: 136,
        height: 136,
        child: Padding(
          padding: const EdgeInsets.all(26),
          child: earned == null
              ? Icon(Icons.school_rounded, size: 46, color: UiColors.lilac.text)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        '$earned',
                        style: TextStyle(
                          color: UiColors.lilac.text,
                          fontSize: 32,
                          height: 1.1,
                          letterSpacing: -1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        required == null ? '학점' : '/ $required학점',
                        style: TextStyle(
                          color: UiColors.lilac.text,
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// 연보라 위에서 채운 만큼을 나타내는 진한 보라.
const _ringColor = Color(0xFF5B3BD6);

class _RingPainter extends CustomPainter {
  const _RingPainter(this.ratio);

  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFE5DCFF);
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (ratio > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * ratio,
        false,
        paint..color = _ringColor,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.ratio != ratio;
}

/// 주전공·교양 같은 구분마다 채운 만큼을 막대로 보여준다. 학교 표에 기준이 없는
/// 구분은 비교할 수 없어 뺀다.
class _AreaBars extends StatelessWidget {
  const _AreaBars({required this.credit});

  final GraduationCreditSummary credit;

  static const _colors = [
    _ringColor,
    Color(0xFFFF7D66),
    Color(0xFFFFC21F),
    UiColors.blue,
  ];

  @override
  Widget build(BuildContext context) {
    final areas = [
      for (final c in GraduationCreditScreen.groupCategories(credit.categories))
        if ((c.required ?? 0) > 0) c,
    ];
    if (areas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Column(
        children: [
          for (final (i, area) in areas.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(area.label, style: rowTitleStyle)),
                      Text(
                        '${area.earned} / ${area.required}',
                        style: rowSubStyle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (area.earned / area.required!).clamp(0.0, 1.0),
                      minHeight: 12,
                      borderRadius: BorderRadius.circular(6),
                      color: _colors[i % _colors.length],
                      backgroundColor: UiColors.chip,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 내 정보 줄. 이름을 아직 못 받았으면 "내 정보"라고만 보여준다.
class _MyInfoRow extends StatelessWidget {
  const _MyInfoRow({super.key, required this.student, required this.onTap});

  final ValueListenable<StudentInfoResponse?>? student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final student = this.student;
    return student == null
        ? _row(null)
        : ValueListenableBuilder(
            valueListenable: student,
            builder: (_, info, _) => _row(info),
          );
  }

  Widget _row(StudentInfoResponse? info) {
    final name = info?.name?.trim() ?? '';
    final detail = [
      for (final v in [info?.department, info?.grade])
        if (v != null && v.trim().isNotEmpty) v.trim(),
    ].join(' ');
    return FieldRow(
      leading: FieldBubble.icon(
        field: UiColors.peach,
        icon: Icons.person_rounded,
      ),
      title: name.isEmpty ? '내 정보' : name,
      subtitle: detail.isEmpty ? '눌러서 확인해요' : detail,
      trailing: _CollectionScreenState._chevron,
      onTap: onTap,
    );
  }
}

/// 화면 맨 아래의 작은 글자 버튼.
class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(
          label,
          style: const TextStyle(
            color: UiColors.sub,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
