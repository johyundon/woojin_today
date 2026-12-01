import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/open_link.dart';

/// 외부 자료의 출처와 라이선스를 알리는 작은 글. 밑줄 친 부분을 누르면
/// 브라우저로 연다(자료 이용 조건, 2026-11-29).
class DataCredit extends StatelessWidget {
  const DataCredit({super.key, required this.links, this.note, this.openLink});

  /// (보이는 글자, 주소).
  final List<(String, String)> links;

  /// 링크 뒤에 붙는 설명(예: 자료를 바꿔 썼다는 안내).
  final String? note;

  /// 테스트에서 실제 브라우저 대신 쓴다.
  final Future<void> Function(BuildContext context, String url)? openLink;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: AppColors.textSub,
      fontSize: 11,
      height: 1.4,
      fontWeight: FontWeight.w600,
    );
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (label, url) in links)
          Semantics(
            link: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => (openLink ?? openExternalLink)(context, url),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  label,
                  style: style.copyWith(decoration: TextDecoration.underline),
                ),
              ),
            ),
          ),
        if (note != null) Text(note!, style: style),
      ],
    );
  }
}
