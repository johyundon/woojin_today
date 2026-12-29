import 'package:flutter/material.dart';

import '../../services/credential_storage.dart';
import '../../services/mileage_service.dart';
import '../../services/screen_view_observer.dart';
import '../../services/service_factory.dart';
import '../../services/twin_client.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../widgets/pressable.dart';
import '../../widgets/app_card.dart';
import '../../widgets/top_banner.dart';
import '../../widgets/twin_credentials_form.dart';
import 'models/mileage_models.dart';
import 'widgets/mileage_history_card.dart';
import 'widgets/mileage_scholarship_tab.dart';
import 'widgets/mileage_total_card.dart';

typedef MileageCredentials = ({String userId, String userPwd});

/// "마일리지" 화면(v7 디자인). 현재 점수 카드, 장학 대상자 카드, 적립 내역
/// (내가 이수한 비교과 프로그램)을 보여준다.
///
/// 마일리지는 학기마다 초기화되므로 점수를 쌓이는 값처럼 보이지 않게 했다.
/// 원래 있던 "이번 학기" 합계 카드는 같은 이유로 없앴다.
///
/// 흐름: 학번·비밀번호(자동 로그인 때 저장한 값, 없으면 입력) → T-WIN에 한 번
/// 로그인해 내 점수와 비교과 이수 내역을 받는다(하루 캐시). 당겨서 새로고침하면 캐시를
/// 무시하고 새로 받는다. "장학 대상자" 카드를 누르면 학교 홈페이지의 대상자 공지와
/// 명단 확인 화면으로 간다.
///
/// 학교 API에 없는 값(다음 등급·진행 바, "장학 기준 2,000P")은 숨겼다. 목데이터
/// ([MileageMockData] 등)와 그 값을 그리는 코드는 남겨 두었다.
class MileageScreen extends StatefulWidget {
  const MileageScreen({
    this.service,
    this.readCredentials,
    this.now,
    super.key,
  });

  /// 테스트용 주입 지점들.
  final MileageServiceBase? service;
  final Future<MileageCredentials?> Function()? readCredentials;

  /// 이번 학기를 정할 "지금"(테스트에서 날짜를 고정할 때).
  final DateTime Function()? now;

  @override
  State<MileageScreen> createState() => _MileageScreenState();
}

class _MileageScreenState extends State<MileageScreen> {
  late final MileageServiceBase _service =
      widget.service ?? ServiceFactory.mileage();

  MileageCredentials? _credentials;

  bool _loading = true;
  bool _needCredentials = false;
  String? _error;
  MileageStatus? _status;

  final _idController = TextEditingController();
  final _pwController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _idController.dispose();
    _pwController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final read = widget.readCredentials ?? CredentialStorage().read;
    MileageCredentials? stored;
    try {
      stored = await read();
    } catch (_) {
      stored = null;
    }
    if (!mounted) return;
    if (stored == null) {
      setState(() {
        _loading = false;
        _needCredentials = true;
      });
      return;
    }
    _credentials = stored;
    await _load();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final credentials = _credentials;
    if (credentials == null) return;
    setState(() {
      _loading = _status == null || !forceRefresh;
      _error = null;
    });
    try {
      final status = await _service.fetchStatus(
        userId: credentials.userId,
        userPwd: credentials.userPwd,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _needCredentials = false;
        _status = status;
      });
    } on TwinException catch (e) {
      if (!mounted) return;
      final message = switch (e.failure) {
        TwinFailure.loginFailed => 'T-WIN 로그인에 실패했어요. 학번·비밀번호를 확인해 주세요.',
        TwinFailure.noData => '마일리지 정보를 찾지 못했어요. 잠시 후 다시 시도해 주세요.',
        TwinFailure.network => '네트워크 연결을 확인해 주세요.',
      };
      if (_status != null) {
        // 새로고침이 실패했다고 보고 있던 내용까지 지우지 않는다.
        setState(() => _loading = false);
        showTopBanner(
          context,
          title: '새로 불러오지 못했어요',
          message: message,
          icon: Icons.error_outline_rounded,
        );
        return;
      }
      setState(() {
        _loading = false;
        _error = message;
        // 저장된 비밀번호가 바뀌었을 때도 다시 시도만 되풀이하지 않게, 직접
        // 입력받는다.
        if (e.failure == TwinFailure.loginFailed) {
          _needCredentials = true;
          _idController.text = credentials.userId;
        }
      });
    }
  }

  Future<void> _submitCredentials() async {
    final id = _idController.text.trim();
    final pw = _pwController.text;
    if (id.isEmpty || pw.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _needCredentials = false;
      _loading = true;
    });
    _credentials = (userId: id, userPwd: pw);
    await _load();
  }

  void _openScholarshipTargets() {
    final studentId = _credentials?.userId;
    if (studentId == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.mileageTargets),
        builder: (_) => AppScaffold(
          field: UiColors.butter,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                const AppPageBar(title: '장학 대상자 확인'),
                Expanded(
                  child: MileageScholarshipTab(
                    service: _service,
                    studentId: studentId,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      field: UiColors.butter,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AppPageBar(title: '마일리지'),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.blue,
                backgroundColor: Colors.white,
                onRefresh: () => _load(forceRefresh: true),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    16,
                    4,
                    16,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [..._body()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body() {
    if (_loading) {
      return const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator(color: AppColors.blue)),
      ];
    }
    if (_needCredentials) {
      return [
        TwinCredentialsForm(
          idController: _idController,
          pwController: _pwController,
          error: _error,
          description: '마일리지는 T-WIN에 따로 로그인해서 가져와요. 입력한 값은 저장하지 않아요.',
          buttonLabel: '마일리지 보기',
          onSubmit: _submitCredentials,
        ),
      ];
    }
    final status = _status;
    if (status == null) {
      return [_Message(text: _error ?? '마일리지 정보를 불러오지 못했어요.', onRetry: _load)];
    }
    final semester = semesterRangeOf((widget.now ?? DateTime.now)());
    // 운영시작일이 이번 학기 안인 것만. 날짜를 못 읽은 행은 뺀다.
    final history = [
      for (final e in status.history)
        if (e.parsedDate case final d?
            when !d.isBefore(semester.start) && d.isBefore(semester.end))
          e,
    ];
    return [
      MileageTotalCard(total: status.points),
      const SizedBox(height: 12),
      // 원래 "장학 기준 2,000P" 카드였다. 기준 점수는 API에 없어 숨기고,
      // 같은 자리에서 대상자 확인으로 들어가게 했다.
      _ScholarshipCard(onTap: _openScholarshipTargets),
      const SizedBox(height: 24),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text.rich(
          TextSpan(
            // 서버는 지금까지 이수한 비교과를 모두 주지만, 이번 학기 것만
            // 보여 준다(사용자 요청, 2026-11-15).
            text: '${semester.year}년 ${semester.semester}학기 적립 내역',
            children: [
              if (history.isNotEmpty)
                TextSpan(
                  text: '  ${history.length}건',
                  style: const TextStyle(color: AppColors.blueText),
                ),
            ],
          ),
          style: const TextStyle(
            color: AppColors.textStrong,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 10),
      MileageHistoryCard(activities: [for (final e in history) _toActivity(e)]),
    ];
  }

  static MileageActivity _toActivity(MileageEntry e) {
    final d = e.parsedDate;
    String two(int v) => v.toString().padLeft(2, '0');
    final day = d == null ? e.date : '${d.year}.${two(d.month)}.${two(d.day)}';
    final points = e.points == e.points.truncateToDouble()
        ? e.points.toInt().toString()
        : e.points.toString();
    return MileageActivity(
      title: e.title,
      date: [
        day,
        if (e.department.isNotEmpty) e.department,
        // 이수가 아닌 상태(미이수 등)는 실제 응답에서 못 봤지만 오면 같이 적는다.
        if (e.status.isNotEmpty && e.status != '이수') e.status,
      ].join(' · '),
      points: points,
      icon: _iconFor(e.category),
    );
  }

  /// 활동 영역(예: "취, 창업 지원 Let's DJ (Discover Job)")으로 아이콘을 고른다.
  static IconData _iconFor(String category) {
    if (category.contains('봉사')) return Icons.volunteer_activism_rounded;
    if (category.contains('취') || category.contains('창업')) {
      return Icons.work_rounded;
    }
    if (category.contains('상담') || category.contains('심리')) {
      return Icons.psychology_rounded;
    }
    if (category.contains('학습') || category.contains('학술')) {
      return Icons.school_rounded;
    }
    return Icons.stars_rounded;
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: appCardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Pressable.effect(
            pressedScale: 0.96,
            child: FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                '다시 시도',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 장학 대상자 확인으로 가는 카드.
class _ScholarshipCard extends StatelessWidget {
  const _ScholarshipCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.97,
      child: const AppCard(
        padding: EdgeInsets.fromLTRB(20, 18, 14, 18),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '장학 대상자 확인',
                style: TextStyle(
                  color: UiColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: UiColors.ink),
          ],
        ),
      ),
    );
  }
}
