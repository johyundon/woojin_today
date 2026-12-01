import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/top_banner.dart';

/// [url]을 기기의 브라우저로 연다. 열지 못하면 위쪽 배너로 알린다.
Future<void> openExternalLink(BuildContext context, String url) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    debugPrint('[Link] 열기 실패: $e');
  }
  if (opened || !context.mounted) return;
  showTopBanner(
    context,
    title: '링크를 열지 못했어요',
    message: url,
    icon: Icons.link_off_rounded,
  );
}
