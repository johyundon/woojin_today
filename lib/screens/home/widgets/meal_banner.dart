import 'package:flutter/material.dart';

import '../../../services/cafeteria_menu_service.dart';
import '../../../services/service_factory.dart';
import '../../../theme/ui_colors.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/dish_art.dart';
import '../../../widgets/field_row.dart';
import '../../../widgets/pressable.dart';
import '../../cafeteria/models/cafeteria_menu.dart';
import 'guide_banner.dart';

/// 오늘 화면의 학식 칸. 지금 시각의 끼니([mealAt]: 아침·점심·저녁)에서 첫 식당의
/// 대표 메뉴를 크게 보여 준다. 저녁이 끝나면
/// ([dinnerEndHour]) 내일 첫 끼니를 보여 준다. 메뉴가 없으면 없다고 알리고, 아직
/// 불러오는 중이거나 불러오지 못했으면 안내 문구를 보여준다.
class MealBanner extends StatefulWidget {
  const MealBanner({
    super.key,
    required this.now,
    required this.onTap,
    this.onMenu,
    this.service,
    this.card = false,
  });

  final DateTime now;

  /// 버튼을 눌렀을 때. 보여 주던 날짜(오늘 또는 내일)를 넘긴다.
  final ValueChanged<DateTime> onTap;

  /// 보여 줄 대표 메뉴가 정해지거나 바뀌었을 때(없으면 null). 길 위의 학식 줄에 적는다.
  final ValueChanged<String?>? onMenu;

  /// 학식을 조회하는 서비스. 테스트에서 가짜로 바꿔 끼우려고 주입할 수 있다.
  final CafeteriaMenuServiceBase? service;

  /// 수업이 없는 날처럼 "지금 할 일"이 아닐 때, 그림이 있는 흰 카드로 보여 줄지.
  final bool card;

  /// 저녁이 끝나는 시각. 이때부터 오늘 대신 내일 메뉴를 보여 준다.
  static const dinnerEndHour = 18;

  /// 메뉴를 못 받았을 때 다시 받아 보기까지의 간격.
  static const retryAfter = Duration(minutes: 10);

  /// 하루 순서에 적을 시각과 이름. 메뉴를 받기 전에도 알 수 있게 시각만 본다.
  static ({int minutes, String time, String label}) stopAt(DateTime now) {
    if (now.hour >= dinnerEndHour) {
      return (minutes: 24 * 60, time: '내일', label: '학식');
    }
    return switch (mealAt(now)) {
      CafeteriaMeal.breakfast => (minutes: 480, time: '08:00', label: '아침'),
      CafeteriaMeal.lunch => (minutes: 720, time: '12:00', label: '점심'),
      CafeteriaMeal.dinner => (minutes: 1020, time: '17:00', label: '저녁'),
    };
  }

  @override
  State<MealBanner> createState() => _MealBannerState();
}

/// 식당 하나에서 보여 줄 것: 식당과 그 식당의 대표 메뉴 이름.
typedef MenuRow = ({CafeteriaMenuItem item, String title});

/// 실제 학식 응답에 늘 끼어 있는 음료·김치·장아찌·밥 같은 곁들이.
/// 오늘 화면에서는 빼고 학식 화면에서는 그대로 보여 준다.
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

/// 오늘 화면에서 뺄 곁들이 반찬·음료인지.
bool isSideDish(String dish) {
  final d = dish.trim();
  return _sideExact.contains(d) ||
      _sideSuffixes.any(d.endsWith) ||
      _sideContains.any(d.contains);
}

/// 메뉴 대신 "*크리스마스*"처럼 쉬는 날 표시만 적힌 칸인지.
bool isHolidayNotice(CafeteriaMenuItem item) =>
    item.dishes.isNotEmpty &&
    item.dishes.every((d) => d.startsWith('*') && d.endsWith('*'));

/// 식당마다 곁들이를 뺀 대표 메뉴를 두 개까지 한 줄에 적는다. 다 곁들이면 원래
/// 메뉴를 쓰고, 메뉴가 없는 식당은 뺀다.
List<MenuRow> menuRows(List<CafeteriaMenuItem> items) => [
  for (final item in items)
    if (item.dishes.isNotEmpty)
      (item: item, title: mainDishes(item.dishes).take(2).join(', ')),
];

/// 곁들이를 뺀 메뉴. 다 곁들이면 받은 그대로.
List<String> mainDishes(List<String> dishes) {
  final mains = dishes.where((d) => !isSideDish(d)).toList();
  return mains.isEmpty ? dishes : mains;
}

class _MealBannerState extends State<MealBanner> {
  DailyCafeteriaMenu? _menu;

  /// 내일 메뉴. 저녁이 끝난 뒤에만 받는다. 못 받았으면 null.
  DailyCafeteriaMenu? _tomorrowMenu;

  /// 메뉴를 다 받지 못한 시각. [MealBanner.retryAfter]가 지나면 다시 받는다.
  DateTime? _failedAt;

  static bool _isDinnerOver(DateTime now) =>
      now.hour >= MealBanner.dinnerEndHour;

  DateTime get _tomorrow =>
      DateTime(widget.now.year, widget.now.month, widget.now.day + 1);

  static List<CafeteriaMenuItem> _itemsOf(
    DailyCafeteriaMenu? menu,
    CafeteriaMeal meal,
  ) => [
    for (final item in menu?.itemsFor(meal) ?? const <CafeteriaMenuItem>[])
      if (!isHolidayNotice(item)) item,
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

  /// 지금 끼니. 홈이 다시 그려질 때 [MealBanner.now]가 바뀌면 따라간다.
  CafeteriaMeal get _meal => mealAt(widget.now);

  List<MenuRow> get _rows {
    final tomorrowMeal = _tomorrowMeal;
    if (tomorrowMeal != null) {
      return menuRows(_itemsOf(_tomorrowMenu, tomorrowMeal));
    }
    return _isDinnerOver(widget.now)
        ? const []
        : menuRows(_itemsOf(_menu, _meal));
  }

  /// 보여 줄 메뉴가 없을 때의 큰 글씨와 작은 글씨(없으면 null).
  (String, String?) get _emptyText {
    const unknown = '학식을 조회할 수 있어요';
    final menu = _menu;
    if (menu == null) return ('오늘의 메뉴는 뭘까요?', unknown);
    if (_hasNoMeal(menu)) return ('오늘은 학식이 없어요', null);
    if (_isDinnerOver(widget.now)) {
      return ('오늘 학식은 끝났어요', _hasNoMeal(_tomorrowMenu) ? null : unknown);
    }
    if (menu.incomplete) return ('오늘의 메뉴는 뭘까요?', unknown);
    return ('${_meal.label} 메뉴가 없어요', '다른 끼니 보러 가기');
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
  void didUpdateWidget(MealBanner oldWidget) {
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
            now.difference(failedAt) >= MealBanner.retryAfter)) {
      _load();
    }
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
      });
    } on CafeteriaMenuException catch (e) {
      // 오늘 화면는 조용히 안내 문구로 남기고, 원인만 로그로 남긴다.
      debugPrint('[Cafeteria] 오늘 화면 학식 조회 실패: $e');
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
      debugPrint('[Cafeteria] 오늘 화면 내일 학식 조회 실패: $e');
      return null;
    }
  }

  String? _reported;

  /// 대표 메뉴가 바뀌었으면 다 그린 뒤에 홈에 알린다.
  void _report(List<MenuRow> rows) {
    final item = rows.firstOrNull?.item;
    final text = item == null
        ? null
        : [
            mainDishes(item.dishes).first,
            if (item.price != null) item.priceText,
          ].join(' ');
    if (text == _reported) return;
    _reported = text;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onMenu?.call(text);
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final tomorrowMeal = _tomorrowMeal;
    final tomorrow = tomorrowMeal != null;
    final label = tomorrow ? '내일 ${tomorrowMeal.label}' : '오늘 ${_meal.label}';
    _report(rows);
    void open() => widget.onTap(tomorrow ? _tomorrow : widget.now);
    if (rows.isEmpty) {
      final (title, detail) = _emptyText;
      if (widget.card) return _card(null, '학식', title, detail, open);
      return GuideBanner(
        field: UiColors.orange,
        tag: '밥 먹을 시간',
        headline: title,
        detail: detail,
        buttonLabel: '학식 보기',
        onTap: open,
      );
    }
    final item = rows.first.item;
    final dish = mainDishes(item.dishes).first;
    final place = [
      item.restaurant,
      if (item.price != null) item.priceText,
    ].join(' ');
    if (widget.card) return _card(dish, label, dish, place, open);
    return GuideBanner(
      field: UiColors.orange,
      tag: '밥 먹을 시간',
      headline: '$label은\n$dish 어때요?',
      detail: place,
      buttonLabel: rows.length == 1 ? '메뉴 보기' : '메뉴 ${rows.length}개 보기',
      onTap: open,
    );
  }

  /// 수업이 없는 날의 학식 카드. [dish]가 있으면 그 그림을, 없으면 아이콘을 둔다.
  Widget _card(
    String? dish,
    String label,
    String title,
    String? detail,
    VoidCallback open,
  ) => Pressable(
    onTap: open,
    pressedScale: 0.98,
    child: AppCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(
        children: [
          SizedBox(
            width: dish == null ? 46 : 76,
            height: 76,
            child: Center(
              child: dish == null
                  ? FieldBubble.icon(
                      field: UiColors.orange,
                      icon: Icons.restaurant_rounded,
                    )
                  : DishArt(dish: dish, size: 76),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: rowSubStyle.copyWith(
                    color: UiColors.orangeText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: rowTitleStyle.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: rowSubStyle,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, color: UiColors.navOff),
        ],
      ),
    ),
  );
}
