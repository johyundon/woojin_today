import 'package:flutter/material.dart';

import '../../../theme/ui_colors.dart';
import '../../../widgets/pressable.dart';

/// 오늘 화면에서 옆으로 넘기는 색 화면 한 장. 위에 큰 문장, 가운데 그림, 아래에
/// 버튼 하나를 둔다. 맨 위 [topInset]만큼은 홈의 날짜 줄이 겹쳐 보이므로 비운다.
class DayPage extends StatelessWidget {
  const DayPage({
    super.key,
    required this.field,
    required this.headline,
    required this.topInset,
    this.tag,
    this.tagIcon,
    this.detail,
    this.picture,
    this.pictureFillsBottom = false,
    this.buttonLabel,
    this.onTap,
  });

  final UiField field;
  final String headline;
  final double topInset;

  /// 문장 위의 작은 표시("계절학기", "겨울방학").
  final String? tag;
  final IconData? tagIcon;
  final String? detail;
  final Widget? picture;

  /// 지도처럼 화면 아래까지 꽉 채우는 그림인지. 아니면 버튼 위 가운데에 놓는다.
  final bool pictureFillsBottom;
  final String? buttonLabel;
  final VoidCallback? onTap;

  static const double buttonHeight = 54;
  static const double buttonBottom = 24;

  @override
  Widget build(BuildContext context) {
    final tag = this.tag;
    final detail = this.detail;
    final picture = this.picture;
    final buttonLabel = this.buttonLabel;
    final onBlue = identical(field, UiColors.fieldBlue);
    final buttonSpace = buttonLabel == null ? 24.0 : buttonHeight + 40;
    return ColoredBox(
      color: field.color,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(22, topInset + 8, 22, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tag != null) ...[
                      _Tag(label: tag, icon: tagIcon, field: field),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      headline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: field.text,
                        fontSize: 29,
                        height: 1.26,
                        letterSpacing: -1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 7),
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: field.text,
                          fontSize: 16,
                          height: 1.4,
                          letterSpacing: -0.3,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (picture != null)
                Expanded(
                  child: pictureFillsBottom
                      ? ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(34),
                          ),
                          child: picture,
                        )
                      : Padding(
                          padding: EdgeInsets.only(bottom: buttonSpace),
                          // 남은 자리에 맞게 줄여, 글이 길어도 버튼을 가리지 않는다.
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: picture,
                            ),
                          ),
                        ),
                ),
            ],
          ),
          if (buttonLabel != null)
            Positioned(
              left: 22,
              right: 22,
              bottom: buttonBottom,
              child: Pressable(
                onTap: onTap ?? () {},
                child: Container(
                  height: buttonHeight,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    // 파란 화면에서는 지도 위에 얹히면 파란 버튼, 파란 바탕에
                    // 바로 놓이면 흰 버튼이다.
                    color: !onBlue
                        ? UiColors.ink
                        : pictureFillsBottom
                        ? UiColors.blue
                        : Colors.white,
                    borderRadius: BorderRadius.circular(buttonHeight / 2),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      buttonLabel,
                      style: TextStyle(
                        color: onBlue && !pictureFillsBottom
                            ? UiColors.blueText
                            : Colors.white,
                        fontSize: 16.5,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.field, this.icon});

  final String label;
  final IconData? icon;
  final UiField field;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: UiColors.blueText),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: UiColors.ink,
              fontSize: 13.5,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// 하루 순서에서 한 자리: 시각과 이름, 그 화면.
class DayStop {
  const DayStop({
    required this.id,
    required this.time,
    required this.label,
    required this.field,
    required this.builder,
  });

  /// 화면을 다시 그려도 같은 자리인지 알아보는 이름.
  final String id;
  final String time;
  final String label;
  final UiField field;

  /// 받은 높이만큼 위를 비우고 그 자리의 화면을 만든다.
  final Widget Function(double topInset) builder;
}

/// 하루를 옆으로 넘겨 보는 자리. 위는 [DayPage]들, 아래는 시각과 이름이 적힌
/// 단추 줄이다. 직접 넘기기 전까지는 [current]를 따라간다.
class DayPager extends StatefulWidget {
  const DayPager({
    super.key,
    required this.stops,
    required this.current,
    required this.header,
  });

  final List<DayStop> stops;

  /// 지금 볼 차례인 자리의 번호.
  final int current;

  /// 색 화면 위에 겹쳐 두는 날짜·검색·알림 줄. 글자색을 받아 만든다.
  final Widget Function(Color color) header;

  @override
  State<DayPager> createState() => _DayPagerState();
}

class _DayPagerState extends State<DayPager> {
  late int _page = widget.current;
  late final _controller = PageController(initialPage: _page);
  final _keys = <String, GlobalKey>{};

  /// 직접 넘겼으면 true. 그 뒤로는 시간이 흘러도 화면을 옮기지 않는다.
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    _revealPill();
  }

  @override
  void didUpdateWidget(DayPager old) {
    super.didUpdateWidget(old);
    final ids = [for (final s in widget.stops) s.id];
    final shown = _page < old.stops.length ? old.stops[_page].id : '';
    final kept = ids.indexOf(shown);
    final target = _touched && kept >= 0 ? kept : widget.current;
    if (kept < 0) _touched = false;
    if (target == _page) return;
    _page = target;
    // 자리가 늘거나 줄었으면 다 그린 뒤에 옮긴다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _controller.jumpToPage(target);
    });
    _revealPill();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _touched = true;
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// 고른 단추가 가려져 있으면 줄을 밀어 가운데로 데려온다.
  void _revealPill() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _page >= widget.stops.length) return;
      final context = _keys[widget.stops[_page].id]?.currentContext;
      if (context == null) return;
      Scrollable.maybeOf(
        context,
        axis: Axis.horizontal,
      )?.position.ensureVisible(
        context.findRenderObject()!,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(16) / 16;
    final topInset = media.padding.top + 50;
    final height =
        topInset +
        (media.size.height * 0.53).clamp(390.0, 460.0) +
        (scale > 1 ? (scale - 1) * 130 : 0);
    final page = _page.clamp(0, widget.stops.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(34),
          ),
          child: SizedBox(
            height: height,
            child: Stack(
              children: [
                PageView.builder(
                  key: const ValueKey('day-pages'),
                  controller: _controller,
                  itemCount: widget.stops.length,
                  onPageChanged: (i) {
                    if (i == _page) return;
                    setState(() => _page = i);
                    _touched = true;
                    _revealPill();
                  },
                  itemBuilder: (context, i) => _KeepAlive(
                    key: ValueKey(widget.stops[i].id),
                    child: widget.stops[i].builder(topInset),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: media.padding.top,
                  child: widget.header(widget.stops[page].field.text),
                ),
              ],
            ),
          ),
        ),
        if (widget.stops.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 4),
            child: Row(
              children: [
                for (final (i, stop) in widget.stops.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _StopPill(
                    key: _keys.putIfAbsent(stop.id, GlobalKey.new),
                    stop: stop,
                    selected: i == page,
                    onTap: () => _goTo(i),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _StopPill extends StatelessWidget {
  const _StopPill({
    super.key,
    required this.stop,
    required this.selected,
    required this.onTap,
  });

  final DayStop stop;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? stop.field.text : UiColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: const BoxConstraints(minHeight: 58, maxWidth: 150),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? stop.field.color : UiColors.chip,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                stop.time,
                maxLines: 1,
                style: TextStyle(
                  color: selected ? color : UiColors.sub,
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                stop.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  height: 1.3,
                  letterSpacing: -0.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 옆으로 넘겨도 받아 둔 메뉴와 길을 버리지 않게 화면을 살려 둔다.
class _KeepAlive extends StatefulWidget {
  const _KeepAlive({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
