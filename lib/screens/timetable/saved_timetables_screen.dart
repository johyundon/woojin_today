import 'package:flutter/material.dart';

import 'models/saved_timetable.dart';
import 'services/saved_timetable_storage.dart';
import '../../theme/app_colors.dart';
import '../../theme/ui_colors.dart';
import '../../widgets/pressable.dart';
import '../../utils/time_format.dart';
import '../../widgets/app_card.dart';
import '../../widgets/woojin_notice.dart';
import 'widgets/course_remove_dialog.dart' show showAppConfirmModal;
import 'widgets/course_result_tile.dart' show scheduleLabel;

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
    final ok = await showAppConfirmModal(
      context,
      title: '저장한 시간표를 삭제할까요?',
      message: '"${item.name}"은 되돌릴 수 없어요.',
      cancelLabel: '취소',
      confirmLabel: '삭제',
    );
    if (!ok || !mounted) return;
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

  String _formatSavedAt(DateTime dt) =>
      '${dt.year}년 ${dt.month}월 ${dt.day}일 '
      '${koreanTime(dt.hour * 60 + dt.minute)}에 저장';

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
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
                  ? Center(
                      child: SingleChildScrollView(
                        child: WoojinNotice(
                          title: '아직 저장한 시간표가 없어요.',
                          detail: '시간표를 만들고 저장하면 여기에서 비교할 수 있어요.',
                          buttonLabel: '시간표로 돌아가기',
                          onTap: () => Navigator.of(context).pop(),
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

  Widget _textButton({
    Key? key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Pressable(
      key: key,
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: AppColors.textBody),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textBody,
                fontSize: 13,
                fontWeight: FontWeight.w600,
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
      child: Pressable.effect(
        pressedScale: 0.98,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(18),
          decoration: appCardBox(),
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
              const SizedBox(height: 2),
              Text(
                '${item.year}년 ${item.semester}학기, '
                '${item.courses.length}과목',
                style: subStyle,
              ),
              Text(_formatSavedAt(item.savedAt), style: subStyle),
              _buildPreferredToggle(item),
              const SizedBox(height: 10),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Pressable(
                    pressedScale: 0.93,
                    onTap: () => Navigator.of(context).pop(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 11,
                      ),
                      decoration: colorBox(UiColors.dark),
                      child: const Text(
                        '시간표로 보기',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  _textButton(
                    icon: expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    label: expanded ? '과목 접기' : '과목 보기',
                    onTap: () => setState(
                      () => _expandedIndex = expanded ? null : index,
                    ),
                  ),
                  _textButton(
                    key: ValueKey('saved-delete-${item.id}'),
                    icon: Icons.delete_outline_rounded,
                    label: '삭제',
                    onTap: () => _delete(item),
                  ),
                ],
              ),
              if (expanded) ...[
                const SizedBox(height: 10),
                const Divider(color: AppColors.line, height: 17),
                for (final course in item.courses)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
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
                        if (scheduleLabel(course.rawSchedule).isNotEmpty)
                          Text(
                            scheduleLabel(course.rawSchedule),
                            style: subStyle,
                          ),
                      ],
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
