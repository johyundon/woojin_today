import 'package:flutter/material.dart';

import '../../../services/course_catalog_service.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/course_type_name.dart';
import '../../../utils/credit_format.dart';
import '../../../widgets/pressable.dart';
import '../timetable_colors.dart';
import 'course_detail_dialog.dart' show enrollmentLabel;

/// 과목 추가 패널의 검색 결과 한 줄.
///
/// 오른쪽 "담기" 버튼이 시간표에 바로 추가([onAdd])하고, 줄 자체를 탭하면
/// 상세 정보([onViewDetail])가 열린다.
class CourseResultCard extends StatelessWidget {
  const CourseResultCard({
    super.key,
    required this.course,
    required this.onAdd,
    required this.onViewDetail,
  });

  final CourseCatalogItem course;
  final VoidCallback onAdd;
  final VoidCallback onViewDetail;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      pressedScale: 0.98,
      onTap: onViewDetail,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: TimetableColors.rowLine)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.courseName,
                    style: const TextStyle(
                      color: AppColors.textStrong,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${course.professor} · ${formatCredit(course.credit)}학점 · ${courseTypeName(course.courseType)}',
                    style: const TextStyle(
                      color: AppColors.textSub,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${course.rawSchedule} · ${course.room}',
                    style: const TextStyle(
                      color: AppColors.textBody,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '담은 학생 ${enrollmentLabel(course)}',
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                Pressable(
                  pressedScale: 0.92,
                  onTap: onAdd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.blueSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '담기',
                      style: TextStyle(
                        color: AppColors.blueText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
