// 자동 로그인을 끄면 전에 저장한 계정이 남지 않는지 확인한다.
import 'package:daejin_app/screens/login_screen.dart';
import 'package:daejin_app/services/credential_storage.dart';
import 'package:daejin_app/services/portal_login_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// 어떤 계정이든 로그인에 성공하는 가짜 서비스.
class _FakeLogin implements PortalLoginServiceBase {
  @override
  Future<PortalLoginResult> login({
    required String userId,
    required String userPwd,
  }) async => const PortalLoginResult(
    success: true,
    userId2: 'u',
    jsessionId: 'j',
    wmonid: 'w',
  );
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: LoginScreen(portalLoginService: _FakeLogin())),
  );
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).at(0), 'NEW');
  await tester.enterText(find.byType(TextField).at(1), 'newpw');
  await tester.tap(find.text('로그인'));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({
      'daejin_user_id': 'OLD',
      'daejin_user_pwd': 'oldpw',
    });
  });

  testWidgets('끄는 즉시 저장된 계정을 지운다', (tester) async {
    await _pump(tester);
    expect((await CredentialStorage().read())?.userId, 'OLD');
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(await CredentialStorage().read(), isNull);
  });

  testWidgets('끄고 로그인하면 예전 계정도 새 계정도 저장하지 않는다', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(Switch));
    await _login(tester);
    expect(find.byType(LoginScreen), findsNothing);
    expect(await CredentialStorage().read(), isNull);
  });

  testWidgets('켠 채로 로그인하면 새 계정으로 바뀐다', (tester) async {
    await _pump(tester);
    await _login(tester);
    expect(find.byType(LoginScreen), findsNothing);
    expect((await CredentialStorage().read())?.userId, 'NEW');
  });
}
