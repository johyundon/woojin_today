import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/student_info_service.dart';
import '../theme/sky_colors.dart';
import '../utils/wide_layout.dart';
import '../widgets/mascot_sticker.dart';
import '../widgets/pressable.dart';
import '../widgets/sky.dart';
import 'home/widgets/home_bottom_nav.dart';
import 'home/widgets/home_top_icon_button.dart';
import 'search/app_features.dart';

/// "전체" 화면. 예전의 모아보기와 MY 메뉴를 하나로 합쳤다(2026-12-28).
///
/// 위에서부터 내 정보 카드, 쓰임새별로 묶은 기능 아이콘, 이용약관·로그아웃을
/// 보여준다. 탭으로 바로 갈 수 있는 시간표와 일정은 넣지 않는다. 기능을 여는
/// 동작은 검색 화면과 같은 [AppFeatures]를 쓴다.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({
    this.userId2,
    this.onTabTap,
    this.student,
    this.onMyInfo,
    this.onTerms,
    this.onLogout,
    this.onSearch,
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

  static final _groups = [
    (
      title: '매일 써요',
      features: [
        AppFeatures.cafeteria,
        AppFeatures.campusMap,
        AppFeatures.weather,
        AppFeatures.notice,
      ],
    ),
    (
      title: AppFeatures.advisorReady ? '내 학점과 상담' : '내 학점',
      features: [
        AppFeatures.graduationCredit,
        AppFeatures.departmentRank,
        AppFeatures.mileage,
        if (AppFeatures.advisorReady) AppFeatures.advisor,
        if (AppFeatures.fileShareReady) AppFeatures.fileShare,
      ],
    ),
  ];

  /// 하단 탭 바. 1(전체)은 이미 이 화면이라 아무것도 하지 않는다. 다른 탭은 홈이
  /// 넘겨준 [onTabTap]이 그 탭 화면으로 바꿔 준다(홈 탭은 홈으로 돌아감). 콜백이
  /// 없으면 홈 탭만 이전 화면으로 돌아간다.
  void _onTabTap(BuildContext context, int index) {
    if (index == 1) return;
    final callback = onTabTap;
    if (callback != null) {
      callback(index);
    } else if (index == 2) {
      Navigator.of(context).pop();
    }
  }

  Widget _groupCard(
    BuildContext context,
    ({String title, List<AppFeature> features}) group,
  ) {
    final links = FeatureLinks(userId2: userId2, onTabTap: onTabTap);
    return SkyCard(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              group.title,
              style: const TextStyle(
                color: SkyColors.navy,
                fontSize: 17,
                height: 1.4,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            // 한 줄에 네 개. 다섯 번째부터는 다음 줄로 넘어간다.
            builder: (context, constraints) => Wrap(
              runSpacing: 14,
              children: [
                for (final feature in group.features)
                  SizedBox(
                    width: constraints.maxWidth / 4,
                    child: _FeatureCell(
                      feature: feature,
                      onTap: () => feature.openAndRecord(context, links),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = [for (final g in _groups) _groupCard(context, g)];
    // 밝은 바탕이라 상태 표시줄 글자(시계·배터리)를 어둡게 그린다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: SkyColors.sky.colors.last,
        extendBody: true,
        bottomNavigationBar: HomeBottomNav(
          selectedIndex: 1,
          onTap: (i) => _onTabTap(context, i),
        ),
        body: SkyBackground(
          child: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, right: 4),
                    child: Row(
                      children: [
                        const Expanded(child: Text('전체', style: skyTitleStyle)),
                        HomeV7IconButton(
                          asset: HomeV7IconButton.searchAsset,
                          semanticLabel: '검색',
                          onTap: () => onSearch?.call(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _MyInfoCard(
                    key: const ValueKey('my-info-card'),
                    student: student,
                    onTap: () => onMyInfo?.call(),
                  ),
                  const SizedBox(height: 12),
                  // 넓은 화면(펼친 듀오 등)에서는 두 묶음을 나란히 둔다.
                  if (isWideLayout(context))
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, card) in cards.indexed) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(child: card),
                        ],
                      ],
                    )
                  else
                    for (final (i, card) in cards.indexed) ...[
                      if (i > 0) const SizedBox(height: 12),
                      card,
                    ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _TextLink(label: '이용약관', onTap: () => onTerms?.call()),
                      _TextLink(label: '로그아웃', onTap: () => onLogout?.call()),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 맨 위 내 정보 카드. 이름을 아직 못 받았으면 "내 정보"라고만 보여준다.
class _MyInfoCard extends StatelessWidget {
  const _MyInfoCard({super.key, required this.student, required this.onTap});

  final ValueListenable<StudentInfoResponse?>? student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final student = this.student;
    return Pressable(
      onTap: onTap,
      child: SkyCard(
        solid: true,
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: Color(0xFFD6E8FF),
                shape: BoxShape.circle,
              ),
              // 얼굴만 보이게 그림의 위쪽 가운데를 확대해 둔다.
              child: const OverflowBox(
                maxWidth: 112,
                maxHeight: 140,
                alignment: Alignment(-0.04, -0.33),
                child: MascotImage(width: 112),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: student == null
                  ? _text(null)
                  : ValueListenableBuilder(
                      valueListenable: student,
                      builder: (_, info, _) => _text(info),
                    ),
            ),
            const Icon(Icons.chevron_right_rounded, color: SkyColors.navOff),
          ],
        ),
      ),
    );
  }

  Widget _text(StudentInfoResponse? info) {
    final name = info?.name?.trim() ?? '';
    final detail = [
      for (final v in [info?.department, info?.grade])
        if (v != null && v.trim().isNotEmpty) v.trim(),
    ].join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name.isEmpty ? '내 정보' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SkyColors.navy,
            fontSize: 20,
            height: 1.35,
            letterSpacing: -0.6,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          detail.isEmpty ? '눌러서 확인해요' : detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: SkyColors.sub,
            fontSize: 15,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

/// 기능 하나: 흰 둥근 네모 아이콘과 이름.
class _FeatureCell extends StatelessWidget {
  const _FeatureCell({required this.feature, required this.onTap});

  final AppFeature feature;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.92,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(feature.icon, color: SkyColors.blue, size: 27),
          ),
          const SizedBox(height: 7),
          // "지도교수 상담"처럼 긴 이름은 글자를 키워도 "…" 없이 줄여서 보인다.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              feature.label,
              maxLines: 1,
              style: const TextStyle(
                color: SkyColors.navy,
                fontSize: 14,
                height: 1.4,
                letterSpacing: -0.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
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
            color: SkyColors.sub,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
