// 약관 동의는 학번별, 온보딩 완료는 기기별로 저장되고, 약관 버전이 오르면 다시
// 받는지 확인한다.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:daejin_app/services/terms_acceptance_storage.dart';

void main() {
  late SharedPreferencesAsync prefs;
  late TermsAcceptanceStorage storage;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    prefs = SharedPreferencesAsync();
    storage = TermsAcceptanceStorage(prefs: prefs);
  });

  test('처음에는 동의·온보딩 기록이 없다', () async {
    expect(await storage.hasAccepted('20211476'), isFalse);
    expect(await storage.hasCompletedOnboarding(), isFalse);
  });

  test('약관은 학번별로 따로 기억한다', () async {
    await storage.markAccepted('20211476');

    expect(await storage.hasAccepted('20211476'), isTrue);
    expect(await storage.hasAccepted('20220001'), isFalse);
  });

  test('온보딩은 기기에 한 번만 기억한다', () async {
    await storage.markOnboardingCompleted();
    expect(await storage.hasCompletedOnboarding(), isTrue);
  });

  test('예전 버전에서 학번별로 저장한 온보딩 기록도 본 것으로 친다', () async {
    await prefs.setBool('daejin_onboarding_done_20211476', true);
    expect(await storage.hasCompletedOnboarding(), isTrue);
  });

  test('예전 버전 약관에 동의했으면 다시 받는다', () async {
    await prefs.setInt(
      'daejin_terms_version_20211476',
      TermsAcceptanceStorage.currentTermsVersion - 1,
    );

    expect(await storage.hasAccepted('20211476'), isFalse);
  });

  test('로그아웃 때 남길 키는 약관·온보딩 기록뿐이다', () {
    expect(
      TermsAcceptanceStorage.isKeptOnLogout('daejin_terms_version_20211476'),
      isTrue,
    );
    expect(
      TermsAcceptanceStorage.isKeptOnLogout('daejin_onboarding_done_20211476'),
      isTrue,
    );
    expect(
      TermsAcceptanceStorage.isKeptOnLogout('daejin_onboarding_done'),
      isTrue,
    );
    expect(
      TermsAcceptanceStorage.isKeptOnLogout('daejin_saved_timetables'),
      isFalse,
    );
    expect(
      TermsAcceptanceStorage.isKeptOnLogout('daejin_terms_accepted'),
      isFalse,
    );
  });
}
