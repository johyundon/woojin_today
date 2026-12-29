import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/graduation_credit_service.dart';
import '../services/student_info_service.dart';
import '../theme/ui_colors.dart';
import '../utils/wide_layout.dart';
import '../widgets/app_card.dart';
import '../widgets/field_row.dart';
import '../widgets/mascot_sticker.dart';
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

  static final _campus = [
    (AppFeatures.campusMap, UiColors.fieldBlue),
    (AppFeatures.notice, UiColors.pinkRed),
    if (AppFeatures.advisorReady) (AppFeatures.advisor, UiColors.purple),
    (AppFeatures.weather, UiColors.orange),
    if (AppFeatures.fileShareReady) (AppFeatures.fileShare, UiColors.dark),
  ];
  static final _records = [
    (AppFeatures.graduationCredit, UiColors.fieldBlue),
    (AppFeatures.departmentRank, UiColors.dark),
    (AppFeatures.mileage, UiColors.yellow),
  ];

  /// 이름이 붙은 카드 하나에 기능들을 한 줄씩 넣는다.
  Widget _group(
    String title,
    List<(AppFeature, UiField)> features, {
    Widget? last,
  }) {
    final rows = [
      for (final (feature, field) in features)
        FieldRow(
          leading: FieldBubble.icon(field: field, icon: feature.icon),
          title: feature.label,
          subtitle: feature.description,
          trailing: _chevron,
          onTap: () => _open(feature),
        ),
      ?last,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(title, style: cardTitleStyle),
        ),
        AppCard(
          child: Column(
            children: [
              for (final (i, row) in rows.indexed)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: i == 0
                      ? null
                      : const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: UiColors.line, width: 2),
                          ),
                        ),
                  child: row,
                ),
            ],
          ),
        ),
      ],
    );
  }

  static const _chevron = Icon(
    Icons.chevron_right_rounded,
    color: UiColors.navOff,
  );

  @override
  Widget build(BuildContext context) {
    final campus = _group('학교생활', _campus);
    final records = _group(
      '내 기록',
      _records,
      last: _MyInfoRow(
        key: const ValueKey('my-info-card'),
        student: widget.student,
        onTap: () => widget.onMyInfo?.call(),
      ),
    );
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
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_credit case final credit?) _AreaBars(credit: credit),
                    // 넓은 화면(펼친 듀오 등)에서는 나란히 둔다.
                    if (isWideLayout(context))
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: campus),
                          const SizedBox(width: 20),
                          Expanded(child: records),
                        ],
                      )
                    else ...[
                      campus,
                      records,
                    ],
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

/// 제목 줄과 졸업까지 남은 학점을 보여주는 파란 칸. 누르면 졸업학점 화면으로 간다.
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
    const field = UiColors.fieldBlue;
    final credit = this.credit;
    final earned = credit == null ? 0 : _earnedOf(credit);
    final required = credit?.totalRequired;
    final headline = credit == null
        ? '몇 학점 남았을까요?'
        : required == null
        ? '$earned학점 들었어요'
        : earned >= required
        ? '모두 채웠어요'
        : '${required - earned}학점 남았어요';
    final small = rowSubStyle.copyWith(
      color: field.text,
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 4,
        16,
        0,
      ),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 4),
              const Expanded(child: Text('전체', style: tabTitleStyle)),
              HomeV7IconButton(
                icon: HomeV7IconButton.searchIcon,
                semanticLabel: '검색',
                color: UiColors.ink,
                onTap: onSearch,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Pressable(
            onTap: onTap,
            child: Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: thickBox(field, radius: 20, depth: 5),
              child: Stack(
                children: [
                  const Positioned(
                    right: 12,
                    top: 14,
                    child: MascotFigure(height: 142),
                  ),
                  Container(
                    constraints: const BoxConstraints(minHeight: 126),
                    padding: const EdgeInsets.fromLTRB(18, 14, 112, 14),
                    alignment: Alignment.centerLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('졸업까지', style: small),
                        Text(
                          headline,
                          style: headlineStyle.copyWith(
                            color: field.text,
                            fontSize: 24,
                          ),
                        ),
                        if (required != null && required > 0) ...[
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (earned / required).clamp(0.0, 1.0),
                            minHeight: 11,
                            borderRadius: BorderRadius.circular(6),
                            color: UiColors.yellow.color,
                            backgroundColor: field.edge,
                          ),
                        ],
                        const SizedBox(height: 5),
                        Text(
                          required == null
                              ? '눌러서 졸업학점을 봐요'
                              : '$required학점 중 $earned학점',
                          style: small,
                        ),
                      ],
                    ),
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

/// 주전공·교양 같은 구분마다 채운 만큼을 막대로 보여준다. 학교 표에 기준이 없는
/// 구분은 비교할 수 없어 뺀다.
class _AreaBars extends StatelessWidget {
  const _AreaBars({required this.credit});

  final GraduationCreditSummary credit;

  static const _colors = [
    UiColors.blue,
    Color(0xFFFF5A1F),
    Color(0xFF7A3FF2),
    Color(0xFFFFB700),
  ];

  @override
  Widget build(BuildContext context) {
    final areas = [
      for (final c in GraduationCreditScreen.groupCategories(credit.categories))
        if ((c.required ?? 0) > 0) c,
    ];
    if (areas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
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
        field: UiColors.purple,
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
