import 'dart:async';

import 'package:flutter/material.dart';

import '../../../services/screen_view_observer.dart';
import '../../../theme/ui_colors.dart';
import '../../../utils/text_scale.dart';
import '../../../widgets/pressable.dart';
import '../../notice/models/notice_item.dart';
import '../../notice/notice_detail_screen.dart';
import '../../../widgets/word_text.dart';
import 'home_object.dart';

/// 홈 위쪽의 공지 칸. 최근 공지를 한 장씩 보여 주고 4초마다 옆으로 넘긴다. 누르면
/// 그 공지가 열린다. 보여 줄 것이 없으면(불러오는 중, 실패) 칸을 숨긴다.
class HomeNoticeBanner extends StatefulWidget {
  const HomeNoticeBanner({
    super.key,
    required this.load,
    required this.today,
    this.padding = EdgeInsets.zero,
  });

  /// 공지를 불러오는 방법. 홈은 새 공지 확인이 끝난 뒤 불러온다.
  final Future<List<NoticeItem>> Function() load;

  /// 오늘 날짜. 날이 바뀌면 다시 불러온다.
  final DateTime today;

  /// 바깥 여백. 칸을 숨길 때는 여백도 함께 없어진다.
  final EdgeInsets padding;

  /// 다음 공지로 넘어가는 간격.
  static const autoSlide = Duration(seconds: 4);

  @override
  State<HomeNoticeBanner> createState() => _HomeNoticeBannerState();
}

class _HomeNoticeBannerState extends State<HomeNoticeBanner> {
  final _controller = PageController();
  List<NoticeItem> _items = const [];
  int _page = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(HomeNoticeBanner old) {
    super.didUpdateWidget(old);
    if (!DateUtils.isSameDay(old.today, widget.today)) _load();
  }

  Future<void> _load() async {
    final List<NoticeItem> items;
    try {
      items = await widget.load();
    } catch (e) {
      debugPrint('[HomeNotice] 불러오기 실패: $e');
      return;
    }
    if (!mounted) return;
    setState(() {
      _items = items;
      _page = 0;
    });
    if (_controller.hasClients) _controller.jumpToPage(0);
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (_items.length > 1) {
      _timer = Timer.periodic(HomeNoticeBanner.autoSlide, (_) => _next());
    }
  }

  void _next() {
    if (!mounted || !_controller.hasClients) return;
    // 화면 읽기나 "동작 줄이기"를 쓰면 저절로 넘기지 않는다.
    final media = MediaQuery.of(context);
    if (media.disableAnimations || media.accessibleNavigation) return;
    _controller.animateToPage(
      (_page + 1) % _items.length,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _open(NoticeItem notice) => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: ScreenNames.noticeDetail),
      builder: (_) => NoticeDetailScreen(notice: notice),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: LayoutBuilder(
        builder: (context, box) => _box(context, box.maxWidth),
      ),
    );
  }

  /// 제목 하나라도 한 줄에 다 안 들어가면 두 줄 높이로 잡는다. 넘길 때마다 높이가
  /// 바뀌지 않게 모든 공지를 함께 본다.
  bool _needsTwoLines(BuildContext context, double width) {
    final style = DefaultTextStyle.of(context).style.merge(_titleStyle);
    return _items.any((n) {
      final painter = TextPainter(
        text: TextSpan(text: keepWords(n.title), style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout(maxWidth: width);
      final over = painter.didExceedMaxLines;
      painter.dispose();
      return over;
    });
  }

  Widget _box(BuildContext context, double width) {
    final dots = _items.length > 1 ? _items.length * 9 + 7 : 0;
    final two = _needsTwoLines(
      context,
      width - 14 - 34 - _textLeft - _textRight - dots - 18,
    );
    return Container(
      height: two
          ? 80 + extraTextHeight(context, 54)
          : 60 + extraTextHeight(context, 35),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: UiColors.card,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          const HomeObjectImage(HomeObject.megaphone, size: 34),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _items.length,
              onPageChanged: (i) {
                setState(() => _page = i);
                // 손으로 넘겼으면 그때부터 다시 4초를 센다.
                _restartTimer();
              },
              itemBuilder: (_, i) => Semantics(
                button: true,
                child: Pressable(
                  pressedScale: 0.98,
                  onTap: () => _open(_items[i]),
                  child: _Notice(_items[i]),
                ),
              ),
            ),
          ),
          if (_items.length > 1)
            for (var i = 0; i < _items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(left: 4),
                width: i == _page ? 12 : 5,
                height: 5,
                decoration: BoxDecoration(
                  color: i == _page ? UiColors.ink : const Color(0xFFBFC1CA),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          const SizedBox(width: 18),
        ],
      ),
    );
  }
}

/// 그림과 글, 글과 넘김 점 사이의 여백.
const double _textLeft = 11;
const double _textRight = 8;

const TextStyle _titleStyle = TextStyle(
  color: UiColors.ink,
  fontSize: 15,
  height: 1.25,
  letterSpacing: -0.35,
  fontWeight: FontWeight.w600,
);

class _Notice extends StatelessWidget {
  const _Notice(this.notice);

  final NoticeItem notice;

  @override
  Widget build(BuildContext context) => Container(
    // 빈 곳도 눌리게 투명 바탕을 깐다.
    color: Colors.transparent,
    padding: const EdgeInsets.only(left: _textLeft, right: _textRight),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                '${notice.tag.label} 공지, ${_shortDate(notice.date)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: UiColors.sub,
                  fontSize: 12.5,
                  height: 1.25,
                  letterSpacing: -0.2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (notice.isNew)
              Container(
                margin: const EdgeInsets.only(left: 5),
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: UiColors.red,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        WordText(
          notice.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle,
        ),
      ],
    ),
  );

  /// "2026.11.06" → "11월 6일".
  static String _shortDate(String date) {
    final parts = date.split('.').map(int.tryParse).toList();
    return parts.length == 3 && !parts.contains(null)
        ? '${parts[1]}월 ${parts[2]}일'
        : date;
  }
}
