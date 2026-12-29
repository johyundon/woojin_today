import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../../theme/ui_colors.dart';
import '../../campus_map/models/geo_point.dart';

/// 캠퍼스 그림에 그릴 건물 하나. 이름이 없으면 배경으로만 그린다.
class _Building {
  _Building(this.name, this.outline);

  final String? name;
  final List<Offset> outline;

  late final Rect bounds = outline
      .map((p) => p & Size.zero)
      .reduce((a, b) => a.expandToInclude(b));
}

/// `assets/campus/campus_picture.json`(실제 캠퍼스 길과 건물을 그림 좌표로 옮긴 것,
/// tool/make_campus_picture.py로 만든다).
class _CampusShapes {
  _CampusShapes(this.buildings, this.paths, this.trees);

  final List<_Building> buildings;
  final Path paths;
  final List<Offset> trees;

  static Future<_CampusShapes>? _loading;

  /// 앱을 켠 동안 한 번만 읽는다.
  static Future<_CampusShapes> load() => _loading ??= _read();

  static Future<_CampusShapes> _read() async {
    try {
      final json = jsonDecode(
        await rootBundle.loadString('assets/campus/campus_picture.json'),
      ) as Map<String, dynamic>;
      List<Offset> points(Object? list) => [
        for (final p in list! as List)
          Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
      final paths = Path();
      for (final line in json['paths'] as List) {
        paths.addPolygon(points(line), false);
      }
      return _CampusShapes(
        [
          for (final b in json['buildings'] as List)
            _Building(b['n'] as String?, points(b['p'])),
        ],
        paths,
        points(json['trees']),
      );
    } catch (_) {
      // 다음에 다시 읽어 볼 수 있게 실패는 기억하지 않는다.
      _loading = null;
      rethrow;
    }
  }
}

/// 위도·경도를 그림 좌표로 바꾼다. tool/make_campus_picture.py와 같은 식이다.
Offset _project(GeoPoint p) => Offset(
  (p.lng - 127.1536) * math.cos(37.87 * math.pi / 180) * 111320 * 1.5 + 40,
  (37.8773 - p.lat) * 110990 * 1.5 + 90,
);

/// 오늘 화면에 쓰는 캠퍼스 그림. [route]가 있으면 걷는 길을 파랗게 긋고, [place]
/// 위에 이름표를 띄운다. 눌러서 움직이는 지도는 캠퍼스 지도 화면이다.
class CampusPicture extends StatefulWidget {
  const CampusPicture({
    super.key,
    required this.place,
    required this.placeName,
    this.route,
    this.bottomInset = 0,
  });

  final GeoPoint place;
  final String placeName;
  final List<GeoPoint>? route;

  /// 그림 아래쪽을 버튼이 가리는 높이. 길과 이름표를 이만큼 위로 올린다.
  final double bottomInset;

  @override
  State<CampusPicture> createState() => _CampusPictureState();
}

class _CampusPictureState extends State<CampusPicture> {
  _CampusShapes? _shapes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final shapes = await _CampusShapes.load();
      if (mounted) setState(() => _shapes = shapes);
    } catch (e) {
      debugPrint('[Home] 캠퍼스 그림 읽기 실패: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final shapes = _shapes;
    return ColoredBox(
      color: _CampusPainter.ground,
      child: shapes == null
          ? const SizedBox.expand()
          : RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _CampusPainter(
                  shapes: shapes,
                  place: widget.place,
                  placeName: widget.placeName,
                  route: widget.route,
                  bottomInset: widget.bottomInset,
                  fontFamily: DefaultTextStyle.of(context).style.fontFamily,
                ),
              ),
            ),
    );
  }
}

class _CampusPainter extends CustomPainter {
  _CampusPainter({
    required this.shapes,
    required this.place,
    required this.placeName,
    required this.route,
    required this.bottomInset,
    required this.fontFamily,
  });

  final _CampusShapes shapes;
  final GeoPoint place;
  final String placeName;
  final List<GeoPoint>? route;
  final double bottomInset;
  final String? fontFamily;

  static const ground = Color(0xFFFFF1C9);
  static const _roadEdge = Color(0xFFF3DC9C);
  static const _shade = Color(0xFFEBD28E);

  /// 건물 지붕과 벽 색. 없는 건물은 흰색이다.
  static const _colors = {
    '인문학관': (Color(0xFFFF9C8A), Color(0xFFE0654F)),
    '사회과학관': (Color(0xFFC6B5FF), Color(0xFF9079DE)),
    '학생회관': (Color(0xFFFFC24A), Color(0xFFDB9416)),
    '중앙도서관': (Color(0xFF8CC0FF), Color(0xFF5490DB)),
    '공대 가동': (Color(0xFF8FDDE6), Color(0xFF4DAFBC)),
    '공대 나동': (Color(0xFF8FDDE6), Color(0xFF4DAFBC)),
    '공대 다동': (Color(0xFF8FDDE6), Color(0xFF4DAFBC)),
    '예술관': (Color(0xFFFFB3D0), Color(0xFFDE7BA2)),
    '미술학관': (Color(0xFFFFB3D0), Color(0xFFDE7BA2)),
    '음악학관': (Color(0xFFFFB3D0), Color(0xFFDE7BA2)),
  };
  static const _plain = (Color(0xFFFFFDF6), Color(0xFFE4D3A4));
  static const _treeColors = [
    Color(0xFF8AD3A5),
    Color(0xFFA5DFAF),
    Color(0xFF74C795),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);

    final named = shapes.buildings.where((b) => b.name == placeName);
    final target = named.isEmpty ? _project(place) : named.first.bounds.center;
    final route = this.route?.map(_project).toList();

    // 길 전체(없으면 건물 둘레)가 보이는 크기로 맞춘다.
    var view = Rect.fromCenter(center: target, width: 260, height: 200);
    if (route != null) {
      view = [
        ...route,
        target,
      ].map((p) => p & Size.zero).reduce((a, b) => a.expandToInclude(b));
    }
    const side = 44.0;
    const top = 58.0;
    final bottom = bottomInset + 26;
    final free = Size(
      math.max(size.width - side * 2, 40),
      math.max(size.height - top - bottom, 40),
    );
    final scale = math.min(
      math.min(
        free.width / math.max(view.width, 1),
        free.height / math.max(view.height, 1),
      ),
      1.25,
    );
    final center = Offset(size.width / 2, top + free.height / 2);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    canvas.translate(-view.center.dx, -view.center.dy);
    _paintGround(canvas);
    for (final building in shapes.buildings) {
      _paintBuilding(canvas, building);
    }
    if (route != null) _paintRoute(canvas, route);
    canvas.restore();

    _paintLabel(
      canvas,
      size,
      center + (target - view.center) * scale - Offset(0, 14 * scale + 12),
    );
  }

  void _paintGround(Canvas canvas) {
    Paint road(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shapes.paths, road(_roadEdge, 21));
    canvas.drawPath(shapes.paths, road(Colors.white, 15));
    for (final (i, tree) in shapes.trees.indexed) {
      canvas.drawOval(
        Rect.fromCenter(
          center: tree + const Offset(3, 9),
          width: 22,
          height: 10,
        ),
        Paint()..color = _shade,
      );
      canvas.drawCircle(
        tree - const Offset(0, 3),
        9 + i % 3 * 2,
        Paint()..color = _treeColors[i % 3],
      );
    }
  }

  void _paintBuilding(Canvas canvas, _Building building) {
    final colors = _colors[building.name];
    final (roof, wall) = colors ?? _plain;
    final lift = Offset(0, colors == null ? 13 : 22);
    final points = building.outline;
    canvas.drawPath(
      Path()
        ..addPolygon([for (final p in points) p + const Offset(9, 7)], true),
      Paint()..color = _shade,
    );
    final wallPaint = Paint()..color = wall;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      canvas.drawPath(
        Path()..addPolygon([a, b, b - lift, a - lift], true),
        wallPaint,
      );
    }
    final top = Path()..addPolygon([for (final p in points) p - lift], true);
    canvas.drawPath(top, Paint()..color = roof);
    canvas.drawPath(
      top,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _paintRoute(Canvas canvas, List<Offset> route) {
    Paint line(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..addPolygon(route, false);
    canvas.drawPath(path, line(Colors.white, 17));
    canvas.drawPath(path, line(UiColors.blue, 11));
    canvas.drawCircle(route.first, 14, Paint()..color = Colors.white);
    canvas.drawCircle(route.first, 8.5, Paint()..color = UiColors.blue);
  }

  /// [tip]을 가리키는 검은 이름표. 화면 밖으로 나가지 않게 옆으로 민다.
  void _paintLabel(Canvas canvas, Size size, Offset tip) {
    final text = TextPainter(
      text: TextSpan(
        text: placeName,
        style: TextStyle(
          color: Colors.white,
          fontFamily: fontFamily,
          fontSize: 15,
          letterSpacing: -0.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = text.width + 28;
    final double left = (tip.dx - width / 2).clamp(
      8.0,
      math.max(8.0, size.width - width - 8),
    );
    final box = Rect.fromLTWH(left, tip.dy - 40, width, 32);
    final paint = Paint()..color = UiColors.ink;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(16)),
      paint,
    );
    canvas.drawPath(
      Path()..addPolygon([
        Offset(tip.dx - 7, box.bottom - 1),
        Offset(tip.dx + 7, box.bottom - 1),
        Offset(tip.dx, box.bottom + 8),
      ], true),
      paint,
    );
    text.paint(canvas, Offset(box.left + 14, box.center.dy - text.height / 2));
    text.dispose();
  }

  @override
  bool shouldRepaint(_CampusPainter old) =>
      old.shapes != shapes ||
      old.placeName != placeName ||
      old.route != route ||
      old.bottomInset != bottomInset;
}
