import 'package:flutter/material.dart';

import '../widgets/app_card.dart';

import '../theme/app_colors.dart';
import '../theme/ui_colors.dart';
import 'student_id_header.dart';

/// 학번 찾기 결과 화면 (v7 디자인 08).
/// 조회된 학번을 보여주고, 그 학번으로 바로 로그인하도록 안내한다.
class StudentIdResultScreen extends StatelessWidget {
  const StudentIdResultScreen({
    super.key,
    required this.studentId,
    required this.name,
  });

  final String studentId;
  final String name;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AppScaffold(
      field: UiColors.sky,
      fieldHeight: 200,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const StudentIdHeader(title: '학번을\n찾았어요!'),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset + 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 작은 화면에서 글자를 키우면 카드만 위아래로 밀어 본다.
                    Expanded(
                      child: SingleChildScrollView(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 34,
                          ),
                          decoration: studentIdCardDecoration,
                          child: Column(
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: AppColors.blue,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x0F14171A),
                                      offset: Offset(0, 4),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                '$name님의 학번은',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSub,
                                  fontSize: 16,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  studentId,
                                  style: const TextStyle(
                                    color: AppColors.blueText,
                                    fontSize: 44,
                                    height: 1.4,
                                    letterSpacing: -0.7,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    StudentIdWideButton(
                      label: '로그인하러 가기',
                      onPressed: () => Navigator.of(context).pop(studentId),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
