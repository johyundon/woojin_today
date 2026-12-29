import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/cafeteria_menu_service.dart';
import '../../services/service_factory.dart';
import '../../theme/ui_colors.dart';
import '../../utils/wide_layout.dart';
import '../../widgets/app_card.dart';
import '../../widgets/dish_art.dart';
import '../../widgets/field_row.dart';
import '../../widgets/pressable.dart';
import '../home/widgets/home_bottom_nav.dart';
import '../home/widgets/meal_page.dart' show mainDishes;
import 'models/cafeteria_menu.dart';
import 'widgets/cafeteria_venue_tabs.dart';
import 'widgets/cafeteria_week_row.dart';

/// 학식 화면. 위쪽 노란 칸에서 끼니를 고르고 첫 메뉴를 그림과 함께 크게 보여준다.
/// 그 아래에서 날짜(오늘이 왼쪽 끝)와 식당을 고르면 나머지 메뉴가 한 줄씩 나온다.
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
  late DateTime _selectedDate = DateUtils.dateOnly(widget.initialDate ?? _now);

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

  /// 보여 줄 끼니. 고르지 않았으면 오늘은 지금 시각의 끼니, 다른 날은 점심이고,
  /// 그 끼니에 메뉴가 없으면 메뉴가 있는 첫 끼니다.
  CafeteriaMeal get _meal {
    final picked = _pickedMeal;
    if (picked != null) return picked;
    final usual = _isToday ? mealAt(_now) : CafeteriaMeal.lunch;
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
    final items = menu.itemsFor(meal);
    if (_venue == null) return items;
    return items.where((item) => item.venue == _venue).toList();
  }

  @override
  Widget build(BuildContext context) {
    final onTabTap = widget.onTabTap;
    final items = _itemsFor(_meal);
    final incomplete =
        !_loading && !_loadFailed && (_menu?.incomplete ?? false);
    final others = items.skip(1).toList();
    // 노란 바탕이라 상태 표시줄 글자를 어둡게 한다.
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
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _hero(items),
              const SizedBox(height: 14),
              CafeteriaDateStrip(
                selectedDate: _selectedDate,
                today: DateUtils.dateOnly(_now),
                onDaySelected: _selectDate,
              ),
              const SizedBox(height: 10),
              CafeteriaVenueTabs(
                selected: _venue,
                onChanged: (v) => setState(() => _venue = v),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: _menuRows(others),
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

  /// 맨 위 노란 칸: 끼니 단추와 첫 메뉴(또는 없다는 안내).
  Widget _hero(List<CafeteriaMenuItem> items) {
    final field = UiColors.lemon;
    final item = items.firstOrNull;
    final meal = _meal;
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: MediaQuery.paddingOf(context).top + 312,
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        MediaQuery.paddingOf(context).top + 10,
        22,
        24,
      ),
      decoration: BoxDecoration(
        color: field.color,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (widget.onTabTap == null)
                Transform.translate(
                  offset: const Offset(-12, 0),
                  child: AppBarButton(
                    label: '뒤로',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      for (final value in CafeteriaMeal.values) ...[
                        if (value != CafeteriaMeal.breakfast)
                          const SizedBox(width: 8),
                        PillButton(
                          label: value.label,
                          selected: value == meal,
                          selectedColor: field.text,
                          color: Colors.white.withValues(alpha: 0.6),
                          textColor: field.text,
                          onTap: () => setState(() => _pickedMeal = value),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            SizedBox(
              height: 180,
              child: Center(
                child: CircularProgressIndicator(color: field.text),
              ),
            )
          else if (item == null)
            _emptyHero()
          else
            _mainDish(item),
        ],
      ),
    );
  }

  Widget _mainDish(CafeteriaMenuItem item) {
    final field = UiColors.lemon;
    final main = item.dishes.isEmpty
        ? item.restaurant
        : mainDishes(item.dishes).first;
    final rest = [
      for (final d in item.dishes)
        if (d != main) d,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(main, style: headlineStyle.copyWith(color: field.text)),
                  const SizedBox(height: 4),
                  Text(
                    _placeOf(item),
                    style: TextStyle(
                      color: field.text,
                      fontSize: 15.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.priceText,
                    style: TextStyle(
                      color: field.text,
                      fontSize: item.price == null ? 15 : 21,
                      height: 1.3,
                      letterSpacing: -0.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Transform.translate(
              offset: const Offset(14, 0),
              child: DishArt(
                dish: main,
                size: math.min(172, MediaQuery.sizeOf(context).width * 0.42),
              ),
            ),
          ],
        ),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            rest.join(', '),
            style: TextStyle(
              color: field.text,
              fontSize: 14.5,
              height: 1.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  /// 메뉴가 없을 때. 못 받은 것과 정말 없는 것을 구분해 말한다.
  Widget _emptyHero() {
    final incomplete = _menu?.incomplete ?? false;
    if (_loadFailed) {
      return SizedBox(
        height: 180,
        child: Center(child: _loadError('학식을 불러오지 못했어요', onField: true)),
      );
    }
    final hasOtherMeal = CafeteriaMeal.values.any(
      (m) => _itemsFor(m).isNotEmpty,
    );
    final day = _isToday ? '오늘은' : '이 날은';
    // 못 받은 식당이 있으면 메뉴가 없는 날인지 알 수 없다(아래에 따로 알린다).
    final text = incomplete
        ? '받은 메뉴가 없어요'
        : hasOtherMeal
        ? '$day ${_meal.label} 메뉴가 없어요'
        : '$day 학식이 없어요!';
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: headlineStyle.copyWith(color: UiColors.lemon.text),
          ),
        ),
        const SizedBox(width: 8),
        DishArt(
          dish: '',
          size: math.min(160, MediaQuery.sizeOf(context).width * 0.4),
        ),
      ],
    );
  }

  /// "데일리밥, 학생식당". 코너 이름이 곧 식당 이름이면 한 번만 적는다.
  static String _placeOf(CafeteriaMenuItem item) =>
      item.restaurant == item.venue.label
      ? item.restaurant
      : '${item.restaurant}, ${item.venue.label}';

  /// 나머지 메뉴. 넓은 화면(펼친 듀오 등)에서는 두 줄로 나란히 놓는다.
  Widget _menuRows(List<CafeteriaMenuItem> items) {
    if (!isWideLayout(context)) {
      return Column(children: [for (final item in items) _MenuRow(item: item)]);
    }
    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _MenuRow(item: items[i])),
              const SizedBox(width: 24),
              Expanded(
                child: i + 1 < items.length
                    ? _MenuRow(item: items[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
      ],
    );
  }

  /// "불러오지 못했어요" 한 줄과 다시 시도 버튼.
  Widget _loadError(String message, {bool onField = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          style: rowTitleStyle.copyWith(
            color: onField ? UiColors.lemon.text : UiColors.sub,
          ),
        ),
        const SizedBox(height: 10),
        Pressable(
          onTap: _loadMenu,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: UiColors.ink,
              borderRadius: BorderRadius.circular(24),
            ),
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

/// 메뉴 한 줄: 접시 그림, 대표 메뉴와 식당, 나머지 반찬, 가격. 반찬은 자르지 않고
/// 전부 보여준다.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.item});

  final CafeteriaMenuItem item;

  @override
  Widget build(BuildContext context) {
    final main = item.dishes.isEmpty
        ? item.restaurant
        : mainDishes(item.dishes).first;
    final rest = [
      for (final d in item.dishes)
        if (d != main) d,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DishArt(dish: main, size: 60),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(main, style: rowTitleStyle),
                Text(
                  _CafeteriaScreenState._placeOf(item),
                  style: rowSubStyle.copyWith(
                    color: UiColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (rest.isNotEmpty) Text(rest.join(', '), style: rowSubStyle),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            item.price == null ? '가격 정보\n없음' : item.priceText,
            textAlign: TextAlign.right,
            style: item.price == null
                ? rowSubStyle
                : rowTitleStyle.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
