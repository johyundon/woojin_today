import 'dart:async';

import 'package:flutter/material.dart';

import '../../../services/cafeteria_menu_service.dart';
import '../../../services/service_factory.dart';
import '../../../theme/app_colors.dart';
import '../../cafeteria/models/cafeteria_menu.dart';
import '../home_colors.dart';
import 'home_mini_card.dart';

/// 연한 파랑 "오늘 점심" 카드(v7). 지금 시각의 끼니([mealAt]: 아침·점심·저녁)
/// 메뉴를 곁들이(음료·김치 등)를 빼고 한 장에 하나씩([menuPages]) 보여 주고,
/// 장이 둘 이상이면 [autoSlide]마다 다음 장으로 넘겨 계속 돈다. 저녁이 끝나면
/// ([dinnerEndHour]) 내일 첫 끼니를 보여 준다. 메뉴가 없으면 없다고 알리고, 아직
/// 불러오는 중이거나 불러오지 못했으면 안내 문구를 보여준다.
class CafeteriaMenuCard extends StatefulWidget {
  const CafeteriaMenuCard({
    super.key,
    required this.now,
    required this.onTap,
    this.service,
  });

  final DateTime now;

  /// 카드를 눌렀을 때. 카드가 보여 주던 날짜(오늘 또는 내일)를 넘긴다.
  final ValueChanged<DateTime> onTap;

  /// 학식을 조회하는 서비스. 테스트에서 가짜로 바꿔 끼우려고 주입할 수 있다.
  final CafeteriaMenuServiceBase? service;

  /// 다음 메뉴 묶음으로 넘어가는 간격.
  static const autoSlide = Duration(seconds: 3);

  /// 저녁이 끝나는 시각. 이때부터 오늘 대신 내일 메뉴를 보여 준다.
  static const dinnerEndHour = 18;

  /// 메뉴를 못 받았을 때 다시 받아 보기까지의 간격.
  static const retryAfter = Duration(minutes: 10);

  @override
  State<CafeteriaMenuCard> createState() => _CafeteriaMenuCardState();
}

/// 카드 한 장에 보여 줄 것: 식당과 그 식당 대표 메뉴 하나.
/// 작은 카드에 두 줄로 두 메뉴를 넣으면 긴 이름이 잘려서(…) 한 장에 하나만 둔다.
typedef LunchPage = ({CafeteriaMenuItem item, List<String> dishes});

/// 실제 학식 응답에 늘 끼어 있는 음료·김치·장아찌·밥 같은 곁들이.
/// 홈 카드에서는 빼고 학식 화면에서는 그대로 보여 준다.
const _sideSuffixes = [
  '우유',
  '콜라',
  '사이다',
  '아이스티',
  '수염차',
  '귤피차',
  '수정과',
  '식혜',
  '김치',
  '깍두기',
  '단무지',
  '피클',
  '치킨무',
  '장아찌',
  '절임',
  '고추지',
  '오복채',
  '쌀밥',
];
const _sideContains = ['요플레', '요구르트', '주스'];
const _sideExact = {'밥', '사과', '귤', '배', '바나나'};

/// 홈 카드에서 뺄 곁들이 반찬·음료인지.
bool isSideDish(String dish) {
  final d = dish.trim();
  return _sideExact.contains(d) ||
      _sideSuffixes.any(d.endsWith) ||
      _sideContains.any(d.contains);
}

/// 메뉴 대신 "*크리스마스*"처럼 쉬는 날 표시만 적힌 칸인지.
bool _isNotice(CafeteriaMenuItem item) =>
    item.dishes.isNotEmpty &&
    item.dishes.every((d) => d.startsWith('*') && d.endsWith('*'));

/// 식당마다 곁들이를 뺀 메뉴를 한 장에 하나씩 둔다. 다 곁들이면 원래 메뉴를 쓰고,
/// 메뉴가 없는 식당은 이름만 한 장.
List<LunchPage> menuPages(List<CafeteriaMenuItem> items) => [
  for (final item in items)
    if (item.dishes.isEmpty)
      (item: item, dishes: const <String>[])
    else
      for (final dish in _mainDishes(item.dishes)) (item: item, dishes: [dish]),
];

List<String> _mainDishes(List<String> dishes) {
  final mains = dishes.where((d) => !isSideDish(d)).toList();
  return mains.isEmpty ? dishes : mains;
}

class _CafeteriaMenuCardState extends State<CafeteriaMenuCard> {
  /// 식당 이름 옆 가격 칩(숨김). 다시 보이려면 true로 바꾼다.
  static const _showPrice = false;

  DailyCafeteriaMenu? _menu;

  /// 내일 메뉴. 저녁이 끝난 뒤에만 받는다. 못 받았으면 null.
  DailyCafeteriaMenu? _tomorrowMenu;
  int _index = 0;
  Timer? _timer;

  /// 메뉴를 다 받지 못한 시각. [CafeteriaMenuCard.retryAfter]가 지나면 다시 받는다.
  DateTime? _failedAt;

  static bool _isDinnerOver(DateTime now) =>
      now.hour >= CafeteriaMenuCard.dinnerEndHour;

  DateTime get _tomorrow =>
      DateTime(widget.now.year, widget.now.month, widget.now.day + 1);

  static List<CafeteriaMenuItem> _itemsOf(
    DailyCafeteriaMenu? menu,
    CafeteriaMeal meal,
  ) => [
    for (final item in menu?.itemsFor(meal) ?? const <CafeteriaMenuItem>[])
      if (!_isNotice(item)) item,
  ];

  /// 다 받았는데 그날 세 끼 모두 메뉴가 없는지. 못 받은 식당이 있으면 false.
  static bool _hasNoMeal(DailyCafeteriaMenu? menu) =>
      menu != null &&
      !menu.incomplete &&
      CafeteriaMeal.values.every((meal) => _itemsOf(menu, meal).isEmpty);

  /// 저녁이 끝났을 때 보여 줄 내일 첫 끼니. 저녁 전이거나 내일 메뉴가 없으면 null.
  CafeteriaMeal? get _tomorrowMeal {
    if (!_isDinnerOver(widget.now)) return null;
    for (final meal in CafeteriaMeal.values) {
      if (_itemsOf(_tomorrowMenu, meal).isNotEmpty) return meal;
    }
    return null;
  }

  /// 지금 끼니. 홈이 다시 그려질 때 [CafeteriaMenuCard.now]가 바뀌면 따라간다.
  CafeteriaMeal get _meal => mealAt(widget.now);

  List<LunchPage> get _pages {
    final tomorrowMeal = _tomorrowMeal;
    if (tomorrowMeal != null) {
      return menuPages(_itemsOf(_tomorrowMenu, tomorrowMeal));
    }
    return _isDinnerOver(widget.now)
        ? const []
        : menuPages(_itemsOf(_menu, _meal));
  }

  /// 보여 줄 메뉴가 없을 때의 큰 글씨와 작은 글씨(null이면 작은 글씨 없음).
  (String, String?) get _emptyText {
    const unknown = '학식을 조회할 수 있어요';
    final menu = _menu;
    if (menu == null) return ('오늘의 메뉴는\n뭘까요?', unknown);
    if (_hasNoMeal(menu)) return ('오늘은 학식이\n없어요', null);
    if (_isDinnerOver(widget.now)) {
      return ('오늘 학식은\n끝났어요', _hasNoMeal(_tomorrowMenu) ? null : unknown);
    }
    if (menu.incomplete) return ('오늘의 메뉴는\n뭘까요?', unknown);
    return ('${_meal.label} 메뉴가\n없어요', '다른 끼니 보러 가기');
  }

  LunchPage? get _page {
    final pages = _pages;
    return pages.isEmpty ? null : pages[_index % pages.length];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// 홈은 매 분 새 시각을 넘겨준다. 날짜가 바뀌었으면(자정을 넘김) 그날 메뉴를
  /// 새로 받고, 저녁이 끝나면 내일 메뉴도 받는다. 못 받은 것이 있으면 잠시 뒤 다시
  /// 받는다. 그 밖에는 끼니만 [_meal]이 따라 바뀌고 다시 받지 않는다.
  @override
  void didUpdateWidget(CafeteriaMenuCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.now;
    final now = widget.now;
    final failedAt = _failedAt;
    final newDay = !DateUtils.isSameDay(before, now);
    if (newDay) {
      // 새 메뉴를 못 받아도 어제 메뉴를 오늘 메뉴로 보여 주지 않는다.
      _menu = null;
      _tomorrowMenu = null;
    }
    if (newDay ||
        _isDinnerOver(before) != _isDinnerOver(now) ||
        (failedAt != null &&
            now.difference(failedAt) >= CafeteriaMenuCard.retryAfter)) {
      _load();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final service = widget.service ?? ServiceFactory.cafeteriaMenu();
    final now = widget.now;
    _failedAt = null;
    try {
      final menu = await service.fetchMenu(now);
      final tomorrowMenu = await _fetchTomorrow(service);
      // 받는 사이 날짜가 바뀌었으면 어제 메뉴라 버린다.
      if (!mounted || !DateUtils.isSameDay(now, widget.now)) return;
      if (menu.incomplete ||
          (_isDinnerOver(now) && (tomorrowMenu?.incomplete ?? true))) {
        _failedAt = now;
      }
      setState(() {
        _menu = menu;
        _tomorrowMenu = tomorrowMenu;
        _index = 0;
      });
      _timer?.cancel();
      _timer = Timer.periodic(CafeteriaMenuCard.autoSlide, (_) {
        // 묶음이 하나뿐이면 다시 그릴 필요가 없다.
        if (mounted && _pages.length > 1) setState(() => _index++);
      });
    } on CafeteriaMenuException catch (e) {
      // 홈 카드는 조용히 안내 문구로 남기고, 원인만 로그로 남긴다.
      debugPrint('[Cafeteria] 홈 카드 학식 조회 실패: $e');
      if (DateUtils.isSameDay(now, widget.now)) _failedAt = now;
    }
  }

  Future<DailyCafeteriaMenu?> _fetchTomorrow(
    CafeteriaMenuServiceBase service,
  ) async {
    if (!_isDinnerOver(widget.now)) return null;
    try {
      return await service.fetchMenu(_tomorrow);
    } on CafeteriaMenuException catch (e) {
      debugPrint('[Cafeteria] 홈 카드 내일 학식 조회 실패: $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final item = page?.item;
    final tomorrowMeal = _tomorrowMeal;
    final (emptyTitle, emptyFooter) = _emptyText;
    final title = page == null ? emptyTitle : page.dishes.join('\n');
    final label = tomorrowMeal != null
        ? '내일 ${tomorrowMeal.label}'
        : _isDinnerOver(widget.now)
        ? '오늘 학식'
        : '오늘 ${_meal.label}';
    const footerLabel = TextStyle(
      color: HomeV7Colors.label,
      fontSize: 12,
      height: 1.4,
      fontWeight: FontWeight.w700,
    );
    // 메뉴 묶음이 바뀔 때 카드 내용을 서서히 바꿔 보여 준다.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: HomeMiniCard(
        key: ValueKey('$label-${_pages.isEmpty ? 0 : _index % _pages.length}'),
        icon: Icons.restaurant_rounded,
        iconColor: AppColors.blueText,
        label: label,
        labelColor: AppColors.textStrong.withValues(alpha: 0.75),
        title: title,
        titleColor: HomeV7Colors.lunchTitle,
        titleFontSize: 20,
        titleMaxLines: 2,
        footer: item == null
            // 글자를 키운 휴대폰에서도 한 줄로 끝까지 보이게 한다.
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(emptyFooter ?? '', style: footerLabel),
              )
            : Row(
                children: [
                  Expanded(
                    child: Text(
                      item.restaurant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: footerLabel,
                    ),
                  ),
                  // 가격 칩은 Figma "03 홈"에 없어 숨겼다.
                  if (_showPrice) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        item.priceText,
                        style: const TextStyle(
                          color: HomeV7Colors.cardTitle,
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
        backgroundColor: AppColors.blueSoft,
        borderColor: AppColors.blueSoftLine,
        onTap: () =>
            widget.onTap(tomorrowMeal != null ? _tomorrow : widget.now),
      ),
    );
  }
}
