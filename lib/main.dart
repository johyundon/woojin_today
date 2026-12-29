import 'package:flutter/material.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

import 'config/kakao_map_config.dart';
import 'screens/splash_screen.dart';
import 'services/analytics_service.dart';
import 'services/notice_background.dart';
import 'services/notice_watcher.dart';
import 'services/notification_service.dart';
import 'services/screen_view_observer.dart';
import 'theme/app_colors.dart';
import 'theme/instant_page_transitions.dart';
import 'utils/text_scale.dart';
import 'widgets/phone_width_frame.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 서로 상관없는 준비라 함께 시작한다.
  await Future.wait([
    runStartupTask(
      '카카오맵',
      () => KakaoMapSdk.instance.initialize(kakaoMapNativeKey),
    ),
    runStartupTask('사용 통계', AnalyticsService.instance.initialize),
    runStartupTask('알림', NotificationService.instance.initialize),
    runStartupTask('새 공지 확인', () async {
      await NoticeBackground.initialize();
      NoticeWatcher().restoreBackground();
    }),
  ]);
  runApp(const MyApp());
}

/// 앱을 켤 때 하는 준비 하나. 실패하거나 [limit]이 지나도 앱은 열리게 한다.
/// 전에는 하나만 실패해도 빈 화면에서 멈췄다.
@visibleForTesting
Future<void> runStartupTask(
  String name,
  Future<void> Function() task, {
  Duration limit = const Duration(seconds: 3),
}) async {
  try {
    await task().timeout(limit);
  } catch (e) {
    debugPrint('[Startup] $name 준비 실패: $e');
  }
}

/// 넓은 화면에서 앱을 아이폰 폭으로 가운데에 세울지([PhoneWidthFrame]).
/// 꽉 채우기로 바꾸면서 꺼 두었다(지우지 않고 남겨 둠).
const bool _centerOnWideScreen = false;

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final _screenViews = ScreenViewObserver(
    AnalyticsService.instance.logScreen,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '우진이의 하루',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [_screenViews],
      // v7: 밝은 바탕에 파랑 포인트. 화면마다 색을 직접 정해 두었고, 테마는
      // 따로 정하지 않은 글자·입력칸·팝업·글자 선택 손잡이의 기본값을 맞춘다.
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        fontFamily: 'Pretendard',
        scaffoldBackgroundColor: AppColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.blue,
          brightness: Brightness.light,
          primary: AppColors.blue,
          surface: Colors.white,
          onSurface: AppColors.textStrong,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: AppColors.blue,
          selectionHandleColor: AppColors.blue,
        ),
        dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
        ),
        // 화면 전환 애니메이션 없이 바로 넘긴다(iOS 뒤로 쓸기는 유지).
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.iOS: InstantPageTransitionsBuilder(),
            TargetPlatform.android: InstantPageTransitionsBuilder(),
          },
        ),
      ),
      // 아이폰 듀오를 펼친 넓은 화면에서 아이폰 폭으로 가운데에 보여 줄지.
      // 지금은 꽉 채워 쓰도록 꺼 두었다(사용자 요청, 2026-11-28).
      // 휴대폰 글자 크기는 따라가되 칸이 감당하는 [maxTextScale]배까지만 키운다.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxTextScale,
        child: _centerOnWideScreen ? PhoneWidthFrame(child: child!) : child!,
      ),
      home: const SplashScreen(),
    );
  }
}
