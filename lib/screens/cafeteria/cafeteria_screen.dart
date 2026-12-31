import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/cafeteria_menu_service.dart';
import '../../services/service_factory.dart';
import '../../theme/ui_colors.dart';
import '../../utils/weekday_labels.dart';
import '../../utils/wide_layout.dart';
import '../../widgets/app_card.dart';
import '../../widgets/color_tile.dart';
import '../../widgets/field_row.dart';
import '../../widgets/pressable.dart';
import '../../widgets/woojin_notice.dart';
import '../../widgets/word_text.dart';
import '../home/widgets/home_bottom_nav.dart';
import '../home/widgets/home_object.dart';
import 'models/cafeteria_menu.dart';
import 'models/dishes.dart';
import 'widgets/cafeteria_venue_tabs.dart';
import 'widgets/cafeteria_week_row.dart';

/// 학식 화면. 위에서 날짜(오늘이 왼쪽 끝)와 끼니, 식당을 고르면 메뉴가 그림
/// 칸으로 나온다.
///
/// 메뉴는 학교 사이트에서 받아 오며([CafeteriaMenuService]), 날짜가 바뀌면 그 날의
/// 메뉴를 다시 조회한다.
class CafeteriaScreen extends StatefulWidget {
  const CafeteriaScreen({
    this.now,
    this.service,
    this.initialDate,
    this.onTabTap,
    super.key,
  });

  /// 처음 보여 줄 날짜. 없으면 오늘.
  final DateTime? initialDate;

  /// 학식을 조회하는 서비스. 테스트에서 가짜로 바꿔 끼우려고 주입할 수 있다.
  final CafeteriaMenuServiceBase? service;

  /// "지금" 기준 시각(오늘 표시와 기본 끼니 고르기에 쓴다). 테스트에서 고정하려고
  /// 주입할 수 있다.
  final DateTime? now;

  /// 하단 탭 바의 다른 탭으로 가는 동작. 있으면 탭 화면으로 보이고, 없으면
  /// 뒤로가기 버튼이 있는 화면으로 보인다.
  final ValueChanged<int>? onTabTap;

  @override
  State<CafeteriaScreen> createState() => _CafeteriaScreenState();
}

class _CafeteriaScreenState extends State<CafeteriaScreen> {
  late final DateTime _now = widget.now ?? DateTime.now();

  /// 저녁이 끝났으면 홈의 학식 칸과 같이 내일부터 보여 준다.
  late final bool _dinnerOver = _now.hour >= dinnerEndHour;
  late final DateTime _tomorrow = DateTime(_now.year, _now.month, _now.day + 1);
  late DateTime _selectedDate = DateUtils.dateOnly(
    widget.initialDate ?? (_dinnerOver ? _tomorrow : _now),
  );

  /// 고른 식당 탭. null이면 "전체".
  CafeteriaVenue? _venue;

  /// 직접 고른 끼니. 고르기 전에는 null이고 [_meal]이 알아서 정한다.
  CafeteriaMeal? _pickedMeal;

  late final CafeteriaMenuServiceBase _service =
      widget.service ?? ServiceFactory.cafeteriaMenu();

  DailyCafeteriaMenu? _menu;
  bool _loading = true;
  bool _loadFailed = false;

  /// 날짜를 빠르게 바꿨을 때 늦게 도착한 이전 응답이 화면을 덮어쓰지 않게 한다.
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    final id = ++_loadId;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final menu = await _service.fetchMenu(_selectedDate);
      if (!mounted || id != _loadId) return;
      setState(() {
        _menu = menu;
        _loading = false;
      });
    } on CafeteriaMenuException catch (e) {
      debugPrint('[Cafeteria] 학식 조회 실패: $e');
      if (!mounted || id != _loadId) return;
      setState(() {
        _menu = null;
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = DateUtils.dateOnly(date);
      _pickedMeal = null;
    });
    _loadMenu();
  }

  bool get _isToday => DateUtils.isSameDay(_selectedDate, _now);

  /// 보여 줄 끼니. 고르지 않았으면 오늘은 지금 시각의 끼니, 저녁이 끝난 뒤의 내일은
  /// 첫 끼니(홈과 같게), 다른 날은 점심이고, 그 끼니에 메뉴가 없으면 메뉴가 있는 첫
  /// 끼니다.
  CafeteriaMeal get _meal {
    final picked = _pickedMeal;
    if (picked != null) return picked;
    final usual = _isToday
        ? mealAt(_now)
        : _dinnerOver && DateUtils.isSameDay(_selectedDate, _tomorrow)
        ? CafeteriaMeal.breakfast
        : CafeteriaMeal.lunch;
    if (_itemsFor(usual).isNotEmpty) return usual;
    for (final meal in CafeteriaMeal.values) {
      if (_itemsFor(meal).isNotEmpty) return meal;
    }
    return usual;
  }

  /// 한 끼니에 보여줄 메뉴(식당 탭으로 거른다).
  List<CafeteriaMenuItem> _itemsFor(CafeteriaMeal meal) {
    final menu = _menu;
    if (menu == null) return const [];
    final items = [
      for (final item in menu.itemsFor(meal))
        if (!isHolidayNotice(item)) item,
    ];
    if (_venue == null) return items;
    return items.where((item) => item.venue == _venue).toList();
  }

  @override
  Widget build(BuildContext context) {
    final onTabTap = widget.onTabTap;
    final items = _itemsFor(_meal);
    final noMenu = !_loading && items.isEmpty;
    final incomplete =
        !_loading && !_loadFailed && (_menu?.incomplete ?? false);
    // 흰 바탕이라 상태 표시줄 글자를 어둡게 한다.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: UiColors.page,
        bottomNavigationBar: onTabTap == null
            ? null
            : HomeBottomNav(
                selectedIndex: HomeTab.cafeteria,
                onTap: (i) {
                  if (i != HomeTab.cafeteria) onTabTap(i);
                },
              ),
        body: SingleChildScrollView(
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + 4,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _titleRow(),
              CafeteriaDateStrip(
                selectedDate: _selectedDate,
                today: DateUtils.dateOnly(_now),
                onDaySelected: _selectDate,
              ),
              // 그날 어느 식당에도 메뉴가 없으면 고를 것이 없다.
              if (_loading || _dayHasMenu)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: CafeteriaVenueTabs(
                    selected: _venue,
                    onChanged: (v) => setState(() => _venue = v),
                  ),
                ),
              const SizedBox(height: 10),
              if (noMenu)
                _notice()
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _loading ? const _LoadingTile() : _menuCards(items),
                ),
              if (incomplete)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(child: _loadError('일부 식당 메뉴를 불러오지 못했어요')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 제목과 끼니 단추.
  Widget _titleRow() {
    final meal = _meal;
    return Padding(
      padding: EdgeInsets.fromLTRB(widget.onTabTap == null ? 8 : 26, 0, 16, 6),
      child: Row(
        children: [
          if (widget.onTabTap == null)
            AppBarButton(label: '뒤로', onTap: () => Navigator.of(context).pop()),
          const Text('학식', style: tabTitleStyle),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                children: [
                  for (final value in CafeteriaMeal.values) ...[
                    if (value != CafeteriaMeal.breakfast)
                      const SizedBox(width: 6),
                    PillButton(
                      label: value.label,
                      selected: value == meal,
                      onTap: () => setState(() => _pickedMeal = value),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 그날 어느 식당이든 메뉴가 있는지.
  bool get _dayHasMenu {
    final menu = _menu;
    return menu != null &&
        CafeteriaMeal.values.any(
          (meal) => menu.itemsFor(meal).any((item) => !isHolidayNotice(item)),
        );
  }

  /// 노란 큰 칸에 올릴 메뉴: 하나뿐이면 그 메뉴, 아니면 가장 싼 메뉴. 가격이 같거나
  /// 견줄 것이 없으면 null.
  static CafeteriaMenuItem? _featured(List<CafeteriaMenuItem> items) {
    if (items.length == 1) return items.first;
    final priced = [
      for (final item in items)
        if (item.price != null && item.dishes.isNotEmpty) item,
    ]..sort((a, b) => a.price!.compareTo(b.price!));
    if (priced.length < 2 || priced.first.price == priced[1].price) return null;
    return priced.first;
  }

  /// 보여 줄 메뉴가 없을 때의 안내. 못 받은 것과 정말 없는 것을 구분해 말하고,
  /// 메뉴가 있을 만한 곳으로 가는 버튼을 둔다.
  Widget _notice() {
    if (_loadFailed) {
      return Center(
        child: WoojinNotice(
          title: '학식을 불러오지 못했어요',
          detail: '잠시 뒤 다시 시도해 주세요.',
          buttonLabel: '다시 시도',
          onTap: _loadMenu,
        ),
      );
    }
    final day = _isToday ? '오늘은' : '이 날은';
    // 못 받은 식당이 있으면 메뉴가 없는 날인지 알 수 없다(아래에 따로 알린다).
    if (_menu?.incomplete ?? false) {
      return const Center(child: WoojinNotice(title: '메뉴를 다 불러오지 못했어요'));
    }
    for (final other in CafeteriaMeal.values) {
      if (_itemsFor(other).isEmpty) continue;
      return Center(
        child: WoojinNotice(
          title: '$day ${_meal.label} 메뉴가 없어요',
          buttonLabel: '${other.label} 메뉴 보기',
          onTap: () => setState(() => _pickedMeal = other),
        ),
      );
    }
    final venue = _venue;
    if (venue != null && _dayHasMenu) {
      return Center(
        child: WoojinNotice(
          title: '$day ${venue.label} 메뉴가 없어요',
          detail: '다른 식당에는 메뉴가 있어요.',
          buttonLabel: '전체 식당 보기',
          onTap: () => setState(() => _venue = null),
        ),
      );
    }
    final next = _nextWeekday;
    final last = DateUtils.addDaysToDate(_now, CafeteriaDateStrip.daysAfter);
    final isTomorrow =
        _isToday && DateUtils.isSameDay(next, DateUtils.addDaysToDate(_now, 1));
    return Center(
      child: WoojinNotice(
        title: '$day 학식이 없어요!',
        detail: _holidayName,
        // 날짜 줄에 없는 날까지는 넘어가지 않는다.
        buttonLabel: next.isAfter(last)
            ? null
            : isTomorrow
            ? '내일 메뉴 보기'
            : '${weekdayLabelsMonFirst[next.weekday - 1]}요일 메뉴 보기',
        onTap: () => _selectDate(next),
      ),
    );
  }

  /// 고른 날짜 뒤에 처음 오는 평일. 주말에는 학식이 없어 건너뛴다.
  DateTime get _nextWeekday {
    var next = DateUtils.addDaysToDate(_selectedDate, 1);
    while (next.weekday > DateTime.friday) {
      next = DateUtils.addDaysToDate(next, 1);
    }
    return next;
  }

  /// 학교가 메뉴 대신 적어 둔 쉬는 까닭("*크리스마스*"의 "크리스마스"). 없으면 null.
  String? get _holidayName {
    for (final meal in CafeteriaMeal.values) {
      for (final item in _menu?.itemsFor(meal) ?? const <CafeteriaMenuItem>[]) {
        if (isHolidayNotice(item)) {
          return item.dishes.first.replaceAll('*', '').trim();
        }
      }
    }
    return null;
  }

  /// "데일리밥, 학생식당". 코너 이름이 곧 식당 이름이면 한 번만 적는다.
  static String _placeOf(CafeteriaMenuItem item) =>
      item.restaurant == item.venue.label
      ? item.restaurant
      : '${item.restaurant}, ${item.venue.label}';

  /// 메뉴 칸. 노란 큰 칸 아래에 두 칸씩, 넓은 화면(펼친 듀오 등)에서는 네 칸씩
  /// 놓는다.
  Widget _menuCards(List<CafeteriaMenuItem> all) {
    final featured = _featured(all);
    final items = [
      for (final item in all)
        if (!identical(item, featured)) item,
    ];
    final columns = isWideLayout(context) ? 4 : 2;
    return Column(
      children: [
        if (featured != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _FeaturedMenu(item: featured, cheapest: all.length > 1),
          ),
        for (var i = 0; i < items.length; i += columns)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            // 한 줄의 카드 높이를 가장 긴 카드에 맞춘다.
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    // 두 칸 줄에 하나만 남으면 옆으로 넓은 카드로 채운다.
                    if (columns == 2 && c == 1 && i + 1 == items.length)
                      const SizedBox.shrink()
                    else ...[
                      if (c > 0) const SizedBox(width: 12),
                      Expanded(
                        child: i + c < items.length
                            ? _MenuCard(
                                item: items[i + c],
                                wide: columns == 2 && i + 1 == items.length,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// "불러오지 못했어요" 한 줄과 다시 시도 버튼.
  Widget _loadError(String message) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: rowTitleStyle.copyWith(color: UiColors.sub)),
        const SizedBox(height: 10),
        Pressable(
          onTap: _loadMenu,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: colorBox(UiColors.dark),
            child: const Text(
              '다시 시도',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 메뉴 하나에 적는 글: 대표 메뉴, 식당, 나머지 반찬, 가격. 반찬은 자르지 않고
/// 전부 보여준다.
class _MenuText {
  _MenuText(CafeteriaMenuItem item)
    : main = item.dishes.isEmpty
          ? item.restaurant
          : mainDishes(item.dishes).first,
      place = _CafeteriaScreenState._placeOf(item),
      price = item.price == null ? '가격 정보 없음' : item.priceText,
      _dishes = item.dishes;

  final String main;
  final String place;
  final String price;
  final List<String> _dishes;

  String get rest => [
    for (final d in _dishes)
      if (d != main) d,
  ].join(', ');
}

/// 노란 큰 칸의 메뉴.
class _FeaturedMenu extends StatelessWidget {
  const _FeaturedMenu({required this.item, required this.cheapest});

  final CafeteriaMenuItem item;

  /// 여러 메뉴 중 가장 싸서 고른 것인지. 하나뿐이면 식당 이름을 위에 적는다.
  final bool cheapest;

  @override
  Widget build(BuildContext context) {
    final text = _MenuText(item);
    final soft = rowSubStyle.copyWith(color: onYellowSoft, fontSize: 14.5);
    return ColorTile(
      object: HomeObject.forDish(text.main),
      objectSize: 124,
      child: Padding(
        padding: const EdgeInsets.only(right: 122),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 116),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(cheapest ? '가장 싼 메뉴' : text.place, style: tileLabelStyle),
              const SizedBox(height: 2),
              FitTitle(
                text.main,
                style: tileTitleStyle.copyWith(
                  fontSize: text.main.length > 8 ? 22 : 27,
                ),
              ),
              if (cheapest) ...[
                const SizedBox(height: 3),
                WordText(text.place, style: soft),
              ],
              if (text.rest.isNotEmpty) WordText(text.rest, style: soft),
              const SizedBox(height: 10),
              Text(
                text.price,
                style: cardTitleStyle.copyWith(
                  fontSize: item.price == null ? 15 : 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 메뉴를 받는 동안 큰 칸 자리에 둔다.
class _LoadingTile extends StatelessWidget {
  const _LoadingTile();

  @override
  Widget build(BuildContext context) => Container(
    height: 156,
    width: double.infinity,
    alignment: Alignment.center,
    decoration: appCardBox(radius: 30),
    child: const Text('메뉴를 불러오는 중이에요', style: rowSubStyle),
  );
}

/// 회색 칸의 메뉴. 그림은 오른쪽 아래에 놓는다.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.item, this.wide = false});

  final CafeteriaMenuItem item;

  /// 한 줄을 혼자 쓰는 칸.
  final bool wide;

  static const double _object = 76;

  @override
  Widget build(BuildContext context) {
    final text = _MenuText(item);
    final price = Text(
      text.price,
      style: item.price == null
          ? rowSubStyle.copyWith(fontSize: 13)
          : rowTitleStyle.copyWith(fontSize: 17),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: appCardBox(radius: 28),
      child: Stack(
        children: [
          Positioned(
            right: 10,
            bottom: 8,
            child: HomeObjectImage(
              HomeObject.forDish(text.main),
              size: _object,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 14, 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WordText(text.place, style: rowSubStyle.copyWith(fontSize: 13)),
                const SizedBox(height: 2),
                FitTitle(
                  text.main,
                  style: cardTitleStyle.copyWith(
                    fontSize: text.main.length > 9 ? 16.5 : 19,
                  ),
                ),
                if (text.rest.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  WordText(
                    text.rest,
                    style: rowSubStyle.copyWith(fontSize: 13.5),
                  ),
                ],
                if (!wide) const Spacer(),
                SizedBox(height: wide ? 14 : _object * 0.62),
                // 가격은 그림 왼쪽에 들어가게 줄인다.
                Padding(
                  padding: const EdgeInsets.only(right: _object - 4),
                  child: FittedBox(fit: BoxFit.scaleDown, child: price),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
