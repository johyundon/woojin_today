import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../services/credential_storage.dart';
import '../../../services/screen_view_observer.dart';
import '../../../services/service_factory.dart';
import '../../../services/session_cache.dart';
import '../../../services/twin_rank_service.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/pressable.dart';
import '../../../widgets/top_banner.dart';
import '../../../widgets/twin_credentials_form.dart';
import '../../../services/department_codes.dart' show fixDepartmentName;
import 'department_codes.dart';
import 'department_picker_screen.dart';
import 'models/department_rank.dart';
import 'models/rank_calculator.dart';
import 'widgets/gpa_ranking_list_card.dart';
import 'widgets/rank_hero_card.dart';
import 'widgets/rank_summary_cards.dart';

typedef Credentials = ({String userId, String userPwd});

/// "학과등수" 결과 화면("저 몇 등이에요?").
///
/// 흐름: 학과 확인("내 정보") → 학번·비밀번호(자동 로그인 때 저장한 값, 없으면 입력)
/// → 학년("내 정보"의 학적 변동 내역, 없으면 학번으로 추정) → T-WIN 평점 조회(7일 캐시)
/// → 등수 계산.
/// 당겨서 새로고침하면 캐시를 무시하고 새로 받는다.
class DepartmentRankScreen extends StatefulWidget {
  const DepartmentRankScreen({
    required this.isDark,
    this.userId2,
    this.department,
    this.grade,
    this.service,
    this.readCredentials,
    this.now,
    super.key,
  });

  final bool isDark;

  /// "내 정보"에서 학과·학년을 읽을 때 쓴다([department]가 없을 때만).
  final String? userId2;

  /// 테스트용. 주면 "내 정보"를 조회하지 않고 이 학과·학년을 쓴다.
  final String? department;
  final int? grade;

  /// 테스트용 주입 지점들.
  final TwinRankServiceBase? service;
  final Future<Credentials?> Function()? readCredentials;
  final DateTime Function()? now;

  @override
  State<DepartmentRankScreen> createState() => _DepartmentRankScreenState();
}

class _DepartmentRankScreenState extends State<DepartmentRankScreen> {
  late final TwinRankServiceBase _service =
      widget.service ?? ServiceFactory.twinRank();

  String? _department;
  int? _grade;
  Credentials? _credentials;

  bool _loading = true;
  bool _needCredentials = false;
  String? _error;
  DepartmentRank? _data;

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
    if (widget.department != null) {
      _department = widget.department;
      _grade = widget.grade;
    } else {
      await _readStudentInfo();
    }
    final read = widget.readCredentials ?? CredentialStorage().read;
    Credentials? stored;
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
    _useCredentials(stored);
    await _load();
  }

  /// "내 정보"(홈에서 이미 불러와 캐시된 값)에서 학과와 학년("3학년")을 읽는다.
  Future<void> _readStudentInfo() async {
    final userId2 = widget.userId2;
    if (userId2 == null) return;
    try {
      final info = await SessionCache.getStudentInfo(
        ServiceFactory.studentInfo(),
        userId2: userId2,
      );
      final department = info.department?.trim();
      _department = department == null ? null : fixDepartmentName(department);
      final digit = RegExp(r'\d').firstMatch(info.grade ?? '')?.group(0);
      _grade = digit == null ? null : int.parse(digit);
    } catch (_) {
      // 못 읽으면 학과는 직접 고르고, 학년은 학번으로 추정한다.
    }
  }

  void _useCredentials(Credentials credentials) {
    _credentials = credentials;
    _grade ??= estimateGrade(
      credentials.userId,
      (widget.now ?? DateTime.now)(),
    );
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final credentials = _credentials;
    final department = _department;
    final grade = _grade;
    if (credentials == null || grade == null) return;
    final code = department == null ? null : departmentCodes[department];
    if (code == null) {
      setState(() {
        _loading = false;
        _error = department == null
            ? '학과 정보를 불러오지 못했어요. 학과를 직접 골라 주세요.'
            : '"$department"의 학과코드를 몰라요. 학과를 직접 골라 주세요.';
      });
      return;
    }

    setState(() {
      _loading = _data == null || !forceRefresh;
      _error = null;
    });
    try {
      final stats = await _service.fetchGradeStats(
        userId: credentials.userId,
        userPwd: credentials.userPwd,
        sustCd: code,
        shyrCd: '$grade',
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _needCredentials = false;
        _data = buildDepartmentRank(
          stats,
          departmentName: department!,
          grade: grade,
        );
      });
    } on TwinRankException catch (e) {
      if (!mounted) return;
      final message = switch (e.failure) {
        TwinRankFailure.loginFailed => 'T-WIN 로그인에 실패했어요. 학번·비밀번호를 확인해 주세요.',
        TwinRankFailure.noData => '성적 정보를 찾지 못했어요. 잠시 후 다시 시도해 주세요.',
        TwinRankFailure.network => '네트워크 연결을 확인해 주세요.',
      };
      if (_data != null) {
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
        if (e.failure == TwinRankFailure.loginFailed) {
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
    _useCredentials((userId: id, userPwd: pw));
    await _load();
  }

  Future<void> _changeDepartment() async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: ScreenNames.departmentPicker),
        builder: (_) => DepartmentPickerScreen(
          currentDepartment: _department ?? '',
          departmentNames: departmentCodes.keys.toList(),
          colleges: const {},
        ),
      ),
    );
    if (selected == null || selected == _department) return;
    setState(() {
      _department = selected;
      _data = null;
    });
    await _load();
  }

  Future<void> _changeGrade() async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            for (var g = 1; g <= 4; g++)
              ListTile(
                title: Text(
                  '$g학년',
                  style: TextStyle(
                    color: AppColors.textStrong,
                    fontWeight: g == _grade ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
                trailing: g == _grade
                    ? const Icon(Icons.check_rounded, color: AppColors.blue)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(g),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (selected == null || selected == _grade) return;
    setState(() {
      _grade = selected;
      _data = null;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    // 밝은 바탕이라 상태 표시줄 글자를 어둡게 한다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: RefreshIndicator(
            color: AppColors.blue,
            backgroundColor: Colors.white,
            onRefresh: () => _load(forceRefresh: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Pressable.icon(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: AppColors.cardShadow,
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textStrong,
                            size: 15,
                            semanticLabel: '뒤로',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_credentials != null) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _Chip(
                              icon: Icons.leaderboard_rounded,
                              label: _department ?? '학과 선택',
                              onTap: _changeDepartment,
                            ),
                            _Chip(label: '$_grade학년', onTap: _changeGrade),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      const Text(
                        '저 몇 등이에요?',
                        style: TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                          letterSpacing: -1.04,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ..._body(),
              ],
            ),
          ),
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
          description: '등수는 T-WIN에 따로 로그인해서 가져와요. 입력한 값은 저장하지 않아요.',
          buttonLabel: '등수 보기',
          onSubmit: _submitCredentials,
        ),
      ];
    }
    final data = _data;
    if (data == null) {
      return [
        _Message(
          text: _error ?? '성적 정보를 불러오지 못했어요.',
          buttonLabel:
              _department != null && departmentCodes.containsKey(_department)
              ? '다시 시도'
              : '학과 고르기',
          onPressed:
              _department != null && departmentCodes.containsKey(_department)
              ? _load
              : _changeDepartment,
        ),
      ];
    }
    return [
      RankHeroCard(data: data),
      const SizedBox(height: 10),
      // 장학 카드(RankSummaryCards.showScholarship)와 과목별 석차 카드
      // (SubjectRankCard)는 실제 데이터가 없어 숨겨 둔다. 코드는 남겨 두었다.
      RankSummaryCards(data: data),
      const SizedBox(height: 10),
      GpaRankingListCard(data: data),
    ];
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap, this.icon});

  final IconData? icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      pressedScale: 0.92,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.blueSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: AppColors.blue),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: const TextStyle(
                color: AppColors.blue,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: AppColors.blue,
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.buttonLabel,
    required this.onPressed,
  });

  final String text;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Pressable.effect(
            pressedScale: 0.96,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.blue,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
