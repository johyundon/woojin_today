import 'package:flutter/material.dart';

import '../../../services/class_schedule_parser.dart';
import '../../../utils/course_type_name.dart';
import '../../../utils/time_format.dart';
import '../../../utils/weekday_labels.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/credit_format.dart';
import '../../../widgets/pressable.dart';
import '../course_filters.dart';
import '../timetable_colors.dart';
import 'timetable_grid.dart' show PendingSlot;

const List<Weekday> _weekdayChipValues = [
  Weekday.mon,
  Weekday.tue,
  Weekday.wed,
  Weekday.thu,
  Weekday.fri,
];

/// 검색창 + 필터 토글 + (펼쳤을 때) 필터 패널 + 활성 필터 칩 로우.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    super.key,
    required this.controller,
    this.focusNode,
    required this.onQueryChanged,
    required this.filters,
    required this.filterPanelOpen,
    required this.onToggleFilterPanel,
    required this.onFiltersChanged,
    required this.availableGrades,
    required this.availableCourseTypes,
    required this.availableCredits,
    required this.availableAreas,
    this.availableDepartments = const [],
    this.onDepartmentSelected,
    required this.pendingSlot,
    required this.onClearPendingSlot,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onQueryChanged;
  final CourseFilters filters;
  final bool filterPanelOpen;
  final VoidCallback onToggleFilterPanel;
  final VoidCallback onFiltersChanged;
  final List<String> availableGrades;
  final List<String> availableCourseTypes;
  final List<double> availableCredits;

  /// 이번 학기 교선 과목에 있는 영역(예: ['1','2','A']). 강의계획서 영역
  /// 목록으로 만든 [CourseFilters.areaByCourse]에서 뽑는다. 아직 못 받았으면
  /// 비어 있고, 그때 영역 팝업엔 안내 문구만 나온다.
  final List<String> availableAreas;

  /// 전공 메뉴에 띄울 학과 이름(내 학과가 맨 앞). 비어 있으면 전공 칩을 숨긴다.
  final List<String> availableDepartments;

  /// 전공 메뉴에서 학과를 고르면(null = 전체) 알린다. 그 학과 과목은 학교에
  /// 따로 물어야 해서, 받아 오고 [CourseFilters.department]를 바꾸는 건 화면이 한다.
  final ValueChanged<String?>? onDepartmentSelected;
  final PendingSlot? pendingSlot;
  final VoidCallback onClearPendingSlot;

  @override
  Widget build(BuildContext context) {
    // 필터를 펼쳐 둔 동안엔 고른 값이 위 필터 칩에 이미 보이므로, 아래에
    // 같은 칩을 또 늘어놓지 않는다(사용자 요청, 2026-11-16). 격자에서 고른
    // 빈 시간 칩만 남긴다. 접으면 무엇이 걸려 있는지 보이게 다시 나온다.
    final activeChips = _buildActiveFilterChips(slotOnly: filterPanelOpen);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      color: AppColors.textMuted,
                      size: 17,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        onChanged: onQueryChanged,
                        style: const TextStyle(
                          color: AppColors.textStrong,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: '과목이나 교수님 검색',
                          hintStyle: TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Pressable.icon(
              onTap: onToggleFilterPanel,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 13),
                // 펼쳐져 있으면 검게 채워 구분한다.
                decoration: BoxDecoration(
                  color: filterPanelOpen ? UiColors.ink : AppColors.fill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: filterPanelOpen ? Colors.white : UiColors.ink,
                      size: 18,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '필터',
                      style: TextStyle(
                        color: filterPanelOpen ? Colors.white : UiColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (filterPanelOpen) ...[
          const SizedBox(height: 12),
          _buildFilterOptionsRow(),
        ],
        if (activeChips.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 33,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: activeChips,
            ),
          ),
        ],
        if (filterPanelOpen) ...[
          const SizedBox(height: 14),
          _buildTimeRangeSlider(),
        ],
      ],
    );
  }

  List<Widget> _buildActiveFilterChips({bool slotOnly = false}) {
    final chips = <Widget>[];

    if (pendingSlot != null) {
      final label =
          weekdayLabelsWeekdaysOnly[_weekdayChipValues.indexOf(
            pendingSlot!.day,
          )];
      chips.add(
        _ActiveChip(
          label:
              '$label요일 '
              '${koreanTimeRange(pendingSlot!.startMinutes, pendingSlot!.endMinutes)}',
          onClear: onClearPendingSlot,
        ),
      );
    }
    if (slotOnly) return chips;
    if (filters.day != null) {
      final label =
          weekdayLabelsWeekdaysOnly[_weekdayChipValues.indexOf(filters.day!)];
      chips.add(
        _ActiveChip(
          label: '$label요일',
          onClear: () {
            filters.day = null;
            onFiltersChanged();
          },
        ),
      );
    }
    if (filters.grade != null) {
      chips.add(
        _ActiveChip(
          label: _gradeLabel(filters.grade!),
          onClear: () {
            filters.grade = null;
            onFiltersChanged();
          },
        ),
      );
    }
    if (filters.courseType != null) {
      chips.add(
        _ActiveChip(
          label: courseTypeName(filters.courseType!),
          onClear: () {
            filters.courseType = null;
            onFiltersChanged();
          },
        ),
      );
    }
    if (filters.department != null) {
      chips.add(
        _ActiveChip(
          label: filters.department!,
          onClear: () => onDepartmentSelected?.call(null),
        ),
      );
    }

    if (filters.credit != null) {
      chips.add(
        _ActiveChip(
          label: '${formatCredit(filters.credit!)}학점',
          onClear: () {
            filters.credit = null;
            onFiltersChanged();
          },
        ),
      );
    }
    for (final area in filters.areas) {
      chips.add(
        _ActiveChip(
          label: '$area영역',
          onClear: () {
            filters.areas.remove(area);
            onFiltersChanged();
          },
        ),
      );
    }
    if (filters.onlineOnly) {
      chips.add(
        _ActiveChip(
          label: '온라인',
          onClear: () {
            filters.onlineOnly = false;
            onFiltersChanged();
          },
        ),
      );
    }

    return chips;
  }

  Widget _buildFilterOptionsRow() {
    return SizedBox(
      height: 33,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FilterDropdownChip<String?>(
            label: '학년',
            selectedLabel: filters.grade == null
                ? null
                : _gradeLabel(filters.grade!),
            options: [
              const _DropdownOption(null, '전체'),
              for (final g in availableGrades)
                _DropdownOption(g, _gradeLabel(g)),
            ],
            onSelected: (value) {
              filters.grade = value;
              onFiltersChanged();
            },
          ),
          const SizedBox(width: 8),
          _FilterDropdownChip<String?>(
            label: '과목 종류',
            selectedLabel: filters.courseType == null
                ? null
                : courseTypeName(filters.courseType!),
            options: [
              const _DropdownOption(null, '전체'),
              for (final t in availableCourseTypes)
                _DropdownOption(t, courseTypeName(t)),
            ],
            onSelected: (value) {
              filters.courseType = value;
              onFiltersChanged();
            },
          ),
          const SizedBox(width: 8),
          if (availableDepartments.isNotEmpty) ...[
            _FilterDropdownChip<String?>(
              label: '전공',
              selectedLabel: filters.department,
              options: [
                const _DropdownOption(null, '전체'),
                for (final d in availableDepartments) _DropdownOption(d, d),
              ],
              onSelected: (value) => onDepartmentSelected?.call(value),
            ),
            const SizedBox(width: 8),
          ],
          _FilterDropdownChip<Weekday?>(
            label: '요일',
            selectedLabel: filters.day == null
                ? null
                : weekdayLabelsWeekdaysOnly[_weekdayChipValues.indexOf(
                    filters.day!,
                  )],
            options: [
              const _DropdownOption(null, '전체'),
              for (var i = 0; i < _weekdayChipValues.length; i++)
                _DropdownOption(
                  _weekdayChipValues[i],
                  weekdayLabelsWeekdaysOnly[i],
                ),
            ],
            onSelected: (value) {
              filters.day = value;
              onFiltersChanged();
            },
          ),
          const SizedBox(width: 8),
          _FilterDropdownChip<double?>(
            label: '학점',
            selectedLabel: filters.credit == null
                ? null
                : '${formatCredit(filters.credit!)}학점',
            options: [
              const _DropdownOption(null, '전체'),
              for (final c in availableCredits)
                _DropdownOption(c, '${formatCredit(c)}학점'),
            ],
            onSelected: (value) {
              filters.credit = value;
              onFiltersChanged();
            },
          ),
          const SizedBox(width: 8),
          _AreaFilterChip(
            selectedAreas: filters.areas,
            availableAreas: availableAreas,
            onChanged: (areas) {
              filters.areas = areas;
              onFiltersChanged();
            },
          ),
          const SizedBox(width: 8),
          _ToggleFilterChip(
            label: '온라인',
            selected: filters.onlineOnly,
            onTap: () {
              filters.onlineOnly = !filters.onlineOnly;
              onFiltersChanged();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimeRangeSlider() {
    return Row(
      children: [
        const Text(
          '시간',
          style: TextStyle(color: TimetableColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RangeSlider(
            values: filters.timeRange,
            min: 8 * 60,
            max: 22 * 60,
            activeColor: TimetableColors.accent,
            inactiveColor: TimetableColors.surfaceElevated,
            onChanged: (values) {
              filters.timeRange = values;
              onFiltersChanged();
            },
          ),
        ),
        Text(
          koreanTimeRange(
            filters.timeRange.start.toInt(),
            filters.timeRange.end.toInt(),
          ),
          style: const TextStyle(
            color: TimetableColors.textSecondary,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.blue,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: _chipTextStyle(Colors.white)),
          const SizedBox(width: 4),
          Pressable.icon(
            onTap: onClear,
            child: const Icon(Icons.close, color: Colors.white, size: 13),
          ),
        ],
      ),
    );
  }
}

/// 필터 칩 글자(v7 디자인 23: 12/800).
TextStyle _chipTextStyle(Color color) => TextStyle(
  color: color,
  fontSize: 12,
  fontWeight: FontWeight.w700,
  height: 1.4,
);

/// 필터 칩 바탕: 고른 상태면 파랑, 아니면 옅은 회색. 모서리 8, 높이 33.
BoxDecoration _chipDecoration(bool active) => BoxDecoration(
  color: active ? AppColors.blue : AppColors.fill,
  borderRadius: BorderRadius.circular(8),
);

/// 단순 켜짐/꺼짐 토글 칩(온라인) — 드롭다운 없이 탭할 때마다 뒤집힌다.
class _ToggleFilterChip extends StatelessWidget {
  const _ToggleFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      pressedScale: 0.93,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: _chipDecoration(selected),
        child: Text(
          label,
          style: _chipTextStyle(selected ? Colors.white : AppColors.textStrong),
        ),
      ),
    );
  }
}

/// "영역" 필터 칩 — Figma 시안(node-id=6-33)처럼 체크박스 여러 개를 동시에
/// 켤 수 있는 팝업을 띄운다. 체크박스를 눌러도 팝업이 바로 닫히지 않도록
/// (한 번에 여러 영역을 고를 수 있어야 하므로) [StatefulBuilder]로 팝업
/// 내부에서만 다시 그린다.
class _AreaFilterChip extends StatelessWidget {
  const _AreaFilterChip({
    required this.selectedAreas,
    required this.availableAreas,
    required this.onChanged,
  });

  final Set<String> selectedAreas;
  final List<String> availableAreas;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final isActive = selectedAreas.isNotEmpty;
    return PopupMenuButton<void>(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) {
        // 메뉴가 열려 있는 동안엔 바깥(StatelessWidget)이 다시 그려져도 이미
        // 띄운 팝업엔 반영이 안 된다 — 팝업이 열릴 때 한 번만 복사해서, 그
        // 안에서는 이 로컬 복사본만 계속 고쳐 쓴다.
        final selected = {...selectedAreas};
        return [
          PopupMenuItem<void>(
            padding: EdgeInsets.zero,
            child: StatefulBuilder(
              builder: (context, setMenuState) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (availableAreas.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          '영역 정보를 아직 못 받았어요.\n잠시 뒤 다시 눌러 주세요.',
                          style: TextStyle(
                            color: TimetableColors.textSecondary,
                          ),
                        ),
                      ),
                    for (final area in availableAreas)
                      CheckboxListTile(
                        value: selected.contains(area),
                        title: Text(
                          kElectiveAreaNames[area] == null
                              ? '$area영역'
                              : '$area영역 ${kElectiveAreaNames[area]}',
                          style: const TextStyle(
                            color: TimetableColors.textPrimary,
                          ),
                        ),
                        activeColor: TimetableColors.accent,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (checked) {
                          if (checked == true) {
                            selected.add(area);
                          } else {
                            selected.remove(area);
                          }
                          setMenuState(() {});
                          onChanged({...selected});
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        ];
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: _chipDecoration(isActive),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '영역',
              style: _chipTextStyle(
                isActive ? Colors.white : AppColors.textStrong,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: isActive ? Colors.white : AppColors.textStrong,
            ),
          ],
        ),
      ),
    );
  }
}

/// 학년 값("2")을 "2학년"으로 보여 준다(사용자 요청, 2026-11-16). 숫자가
/// 아니면(예: 비어 있거나 "전학년") 그대로 둔다.
String _gradeLabel(String grade) {
  final g = grade.trim();
  return int.tryParse(g) != null ? '$g학년' : g;
}

class _DropdownOption<T> {
  const _DropdownOption(this.value, this.label);
  final T value;
  final String label;
}

class _FilterDropdownChip<T> extends StatelessWidget {
  const _FilterDropdownChip({
    required this.label,
    required this.selectedLabel,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final String? selectedLabel;
  final List<_DropdownOption<T>> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final isActive = selectedLabel != null;
    return PopupMenuButton<T>(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      // "전체"는 값이 null이라, 메뉴가 돌려주는 값으로 받으면 "그냥 닫음"과
      // 구분이 안 돼 눌러도 아무 일이 없었다(사용자 지적, 2026-11-16). 그래서
      // 항목을 누를 때 바로 알린다.
      itemBuilder: (context) => [
        for (final option in options)
          PopupMenuItem<T>(
            onTap: () => onSelected(option.value),
            child: Text(
              option.label,
              style: const TextStyle(color: TimetableColors.textPrimary),
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: _chipDecoration(isActive),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isActive ? selectedLabel! : label,
              style: _chipTextStyle(
                isActive ? Colors.white : AppColors.textStrong,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: isActive ? Colors.white : AppColors.textStrong,
            ),
          ],
        ),
      ),
    );
  }
}
