import 'package:shared_preferences/shared_preferences.dart';

/// 북마크한 공지 목록 로컬 저장소. 읽음 표시(`NoticeReadStorage`)처럼 기기에만
/// 저장되고, 로그아웃하면 `logout_cleaner`가 함께 지운다.
class NoticeBookmarkStorage {
  static const _storageKey = 'daejin_bookmarked_notices';

  // 저장소가 없는 환경(위젯 테스트 등)에서는 만들 때 예외가 나므로 쓸 때 만든다.
  late final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  /// 북마크한 공지의 키(`NoticeItem.key`) 집합. 읽지 못하면 빈 집합.
  Future<Set<String>> load() async {
    try {
      return (await _prefs.getStringList(_storageKey))?.toSet() ?? {};
    } catch (_) {
      return {};
    }
  }

  Future<void> save(Set<String> keys) async {
    try {
      await _prefs.setStringList(_storageKey, keys.toList());
    } catch (_) {
      // 저장에 실패해도 이번 실행 동안의 화면 상태에는 영향이 없다.
    }
  }
}
