import 'package:flutter/material.dart';

import 'models/saved_timetable.dart';
import 'services/saved_timetable_storage.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../widgets/pressable.dart';
import '../../widgets/app_card.dart';

/// "저장한 시간표" 목록 화면(상태 9). 전부 로컬(SharedPreferences) 저장분이다.
///
/// 항목의 "시간표로 보기"를 누르면 그 저장분을 [Navigator.pop]으로 돌려줘서
/// 호출한 쪽(TimetableScreen)이 현재 그리드에 반영하게 한다.
class SavedTimetablesScreen extends StatefulWidget {
  const SavedTimetablesScreen({super.key, required this.storage});

  final SavedTimetableStorage storage;

  @override
  State<SavedTimetablesScreen> createState() => _SavedTimetablesScreenState();
}

class _SavedTimetablesScreenState extends State<SavedTimetablesScreen> {
  List<SavedTimetable> _items = [];
  bool _loading = true;
  int? _expandedIndex;

  /// "먼저 보기"로 정한 시간표의 id. 없으면 학교의 내 시간표가 먼저 보인다.
  String? _preferredId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.storage.loadAll();
    final preferredId = await widget.storage.loadPreferredId();
    if (!mounted) return;
    setState(() {
      _items = items;
      _preferredId = preferredId;
      _loading = false;
    });
  }

  Future<void> _delete(SavedTimetable item) async {
    await widget.storage.delete(item.id);
    await _load();
  }

  Future<void> _togglePreferred(SavedTimetable item) async {
    final id = _preferredId == item.id ? null : item.id;
    setState(() => _preferredId = id);
    await widget.storage.setPreferredId(id);
  }

  /// 시간표 화면을 열 때 이 시간표가 먼저 보이게 하는 체크 줄.
  Widget _buildPreferredToggle(SavedTimetable item) {
    final preferred = _preferredId == item.id;
    final color = preferred ? AppColors.blue : AppColors.textSub;
    return Semantics(
      button: true,
      checked: preferred,
      child: Pressable(
        key: ValueKey('preferred-${item.id}'),
        onTap: () => _togglePreferred(item),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Icon(
                preferred
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '시간표를 열 때 먼저 보기',
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatSavedAt(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}.${two(dt.month)}.${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      field: UiColors.aqua,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppPageBar(title: '저장한 시간표', icon: Icons.close_rounded),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _items.isEmpty
                  ? const Center(
                      child: Text(
                        '저장한 시간표가 없어요',
                        style: TextStyle(
                          color: AppColors.textSub,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        20 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: _items.length,
                      itemBuilder: (context, index) =>
                          _buildCard(_items[index], index),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(SavedTimetable item, int index) {
    final expanded = _expandedIndex == index;
    const subStyle = TextStyle(
      color: AppColors.textSub,
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.4,
    );
    return GestureDetector(
      onTap: () => setState(() => _expandedIndex = expanded ? null : index),
      onLongPress: () => _delete(item),
      child: Pressable.effect(
        pressedScale: 0.98,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(18),
          decoration: appCardBox(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            color: AppColors.textStrong,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.year}년 ${item.semester}학기 · '
                          '${item.courses.length}개 과목',
                          style: subStyle,
                        ),
                        Text(_formatSavedAt(item.savedAt), style: subStyle),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Pressable(
                    pressedScale: 0.93,
                    onTap: () => Navigator.of(context).pop(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.blue,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        '시간표로 보기',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              _buildPreferredToggle(item),
              if (expanded) ...[
                const SizedBox(height: 10),
                const Divider(color: AppColors.line, height: 17),
                for (final course in item.courses)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      '${course.courseName} · ${course.professor} · '
                      '${course.rawSchedule}',
                      style: subStyle,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
