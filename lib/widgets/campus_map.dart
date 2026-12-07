import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../theme/app_colors.dart';

/// How a building is highlighted on the map.
enum MapHighlight { brand, lost, found }

/// A widget placed on the map at a building (for example a [MapPinMarker]).
class CampusMapPin {
  const CampusMapPin({
    required this.buildingId,
    required this.child,
    this.offset = Offset.zero,
    this.anchor = Alignment.bottomCenter,
  });

  /// Same ids as assets/buildings.json ('22', 'library', ...).
  final String buildingId;
  final Widget child;

  /// Extra shift in map pixels, to keep two pins on one building apart.
  final Offset offset;

  /// Which point of [child] sits on the building. Bottom centre suits a
  /// teardrop pin, [Alignment.center] suits a round marker.
  final Alignment anchor;
}

/// The real KFUPM campus (feature F7), drawn from OpenStreetMap data in
/// assets/campus_map.json. Because it is drawn and not a picture, it stays
/// sharp when zoomed and follows the light / dark theme.
///
/// * [focusBuildingId] + [zoom]: what the map shows first.
/// * [interactive]: pan and pinch zoom (full-screen maps) or fixed (previews).
/// * [onBuildingTap]: returns the id of the building the user tapped.
class CampusMap extends StatefulWidget {
  const CampusMap({
    super.key,
    this.focusBuildingId,
    this.zoom = 1,
    this.pins = const [],
    this.highlights = const {},
    this.interactive = true,
    this.onBuildingTap,
    this.showAttribution = true,
  });

  final String? focusBuildingId;
  final double zoom;
  final List<CampusMapPin> pins;
  final Map<String, MapHighlight> highlights;
  final bool interactive;
  final ValueChanged<String>? onBuildingTap;
  final bool showAttribution;

  @override
  State<CampusMap> createState() => _CampusMapState();
}

class _CampusMapState extends State<CampusMap> {
  final TransformationController _controller = TransformationController();
  late Future<CampusMapData> _data = CampusMapData.load();

  bool _centered = false;
  Size? _viewport;
  String? _focus;
  double? _zoom;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _data = CampusMapData.load(reload: true));

  double _minScale(CampusMapData data, Size viewport) => math.max(
        viewport.width / data.size.width,
        viewport.height / data.size.height,
      );

  Matrix4 _matrixFor(CampusMapData data, Size viewport) {
    final id = widget.focusBuildingId;
    final focus = (id == null ? null : data.centerOf(id)) ?? data.defaultCenter;
    final s = math.max(widget.zoom, _minScale(data, viewport));
    final tx = (viewport.width / 2 - focus.dx * s)
        .clamp(viewport.width - data.size.width * s, 0.0);
    final ty = (viewport.height / 2 - focus.dy * s)
        .clamp(viewport.height - data.size.height * s, 0.0);
    return Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0);
  }

  /// Centres the map the first time and whenever the focus, zoom or size
  /// changes. Later moves wait for the end of the frame, because the pins
  /// listen to the controller and must not rebuild in the middle of layout.
  void _centerIfNeeded(CampusMapData data, Size viewport) {
    if (_centered &&
        _viewport == viewport &&
        _focus == widget.focusBuildingId &&
        _zoom == widget.zoom) {
      return;
    }
    _viewport = viewport;
    _focus = widget.focusBuildingId;
    _zoom = widget.zoom;
    final matrix = _matrixFor(data, viewport);
    if (!_centered) {
      _centered = true;
      _controller.value = matrix;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.value = matrix;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FutureBuilder<CampusMapData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _MapMessage(colors: colors, onRetry: _retry);
        }
        final data = snapshot.data;
        if (data == null) {
          return ColoredBox(
            color: colors.mapLand,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return LayoutBuilder(
          builder: (context, box) {
            final viewport = box.biggest;
            _centerIfNeeded(data, viewport);
            final onTap = widget.onBuildingTap;
            Widget map = InteractiveViewer(
              transformationController: _controller,
              constrained: false,
              minScale: _minScale(data, viewport),
              maxScale: 4,
              panEnabled: widget.interactive,
              scaleEnabled: widget.interactive,
              child: GestureDetector(
                onTapUp: onTap == null
                    ? null
                    : (details) {
                        final id = data.buildingAt(details.localPosition);
                        if (id != null) onTap(id);
                      },
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: data.size,
                    painter: CampusMapPainter(
                      data: data,
                      colors: colors,
                      highlights: widget.highlights,
                    ),
                  ),
                ),
              ),
            );
            if (!widget.interactive && onTap == null) {
              map = IgnorePointer(child: map);
            }
            return ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(child: map),
                  if (widget.pins.isNotEmpty)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) => _pinLayer(data),
                      ),
                    ),
                  if (widget.showAttribution)
                    Positioned(
                      right: 6,
                      bottom: 4,
                      child: _Attribution(colors: colors),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _pinLayer(CampusMapData data) {
    final matrix = _controller.value;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final pin in widget.pins)
          if (data.centerOf(pin.buildingId) case final center?)
            _place(
                pin, MatrixUtils.transformPoint(matrix, center + pin.offset)),
      ],
    );
  }

  /// Puts [pin] so that its anchor point sits on [point] (screen pixels).
  Widget _place(CampusMapPin pin, Offset point) {
    return Positioned(
      left: point.dx,
      top: point.dy,
      child: FractionalTranslation(
        translation: Offset(-(pin.anchor.x + 1) / 2, -(pin.anchor.y + 1) / 2),
        child: pin.child,
      ),
    );
  }
}

/// A teardrop pin with an icon (or short text), used on top of [CampusMap].
class MapPinMarker extends StatelessWidget {
  const MapPinMarker({
    super.key,
    required this.color,
    this.icon,
    this.label,
    this.size = 40,
  });

  final Color color;
  final IconData? icon;
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: colors.surface, width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x331C1611),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: icon != null
              ? Icon(icon, size: size * 0.45, color: colors.onBrand)
              : Text(
                  label ?? '',
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: colors.onBrand),
                ),
        ),
        CustomPaint(size: const Size(12, 7), painter: _TipPainter(color)),
      ],
    );
  }
}

class _TipPainter extends CustomPainter {
  const _TipPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TipPainter old) => old.color != color;
}

class _Attribution extends StatelessWidget {
  const _Attribution({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          '© OpenStreetMap',
          style: TextStyle(fontSize: 9, color: colors.textSecondary),
        ),
      ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({required this.colors, required this.onRetry});

  final AppColors colors;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: colors.mapLand,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.map_outlined, color: colors.textSecondary),
            const SizedBox(height: 8),
            Text(
              'Could not load the campus map',
              style: TextStyle(color: colors.textSecondary),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

/// A building outline, with its id when it has a building number.
class MapBuilding {
  const MapBuilding(this.id, this.path);

  final String? id;
  final Path path;
}

/// A text drawn on the map (building number or place name).
class MapLabel {
  const MapLabel(this.text, this.position,
      {this.buildingId, this.named = false});

  final String text;
  final Offset position;
  final String? buildingId;
  final bool named;
}

/// The campus map layers read from assets/campus_map.json (map pixels,
/// 1.2 px per metre). Loaded once and kept in memory.
class CampusMapData {
  CampusMapData._({
    required this.size,
    required this.areas,
    required this.roads,
    required this.footpaths,
    required this.buildings,
    required this.trees,
    required this.labels,
  }) : _centers = {
          for (final l in labels)
            if (l.buildingId != null) l.buildingId!: l.position,
        };

  final Size size;

  /// Filled areas: parking, green, sport, water (one path per kind).
  final Map<String, Path> areas;

  /// Roads: service, minor, medium (one open path per kind).
  final Map<String, Path> roads;

  /// Footpaths, already cut into dashes.
  final Path footpaths;
  final List<MapBuilding> buildings;
  final List<Offset> trees;
  final List<MapLabel> labels;
  final Map<String, Offset> _centers;

  static const String asset = 'assets/campus_map.json';

  /// Middle of the academic campus, used when no building is in focus.
  Offset get defaultCenter => const Offset(900, 1000);

  /// Centre of a building on the map, or null if it is not on the map.
  Offset? centerOf(String buildingId) => _centers[buildingId];

  /// Id of the building under [point], or null.
  String? buildingAt(Offset point) {
    for (final b in buildings) {
      if (b.id != null && b.path.contains(point)) return b.id;
    }
    return null;
  }

  static Future<CampusMapData>? _loading;

  static Future<CampusMapData> load({bool reload = false}) {
    if (reload) _loading = null;
    // Decode here instead of loadString: for files over 50 KB loadString
    // moves the work to another isolate, which never finishes in widget
    // tests. Decoding ~70 KB once takes a few milliseconds.
    final future = _loading ??= rootBundle.load(asset).then((bytes) => parse(
        utf8.decode(bytes.buffer
            .asUint8List(bytes.offsetInBytes, bytes.lengthInBytes))));
    // Forget a failed load so the next call (Retry) tries again.
    future.then((_) {}, onError: (Object _) {
      if (identical(_loading, future)) _loading = null;
    });
    return future;
  }

  static CampusMapData parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;

    List<Offset> points(List<dynamic> flat) => [
          for (var i = 0; i + 1 < flat.length; i += 2)
            Offset(
                (flat[i] as num).toDouble(), (flat[i + 1] as num).toDouble()),
        ];

    Path join(List<dynamic> lines, {required bool close}) {
      final path = Path();
      for (final line in lines) {
        final pts = points(line as List<dynamic>);
        if (pts.length < 2) continue;
        path.addPolygon(pts, close);
      }
      return path;
    }

    final areas = {
      for (final e in (json['areas'] as Map<String, dynamic>).entries)
        e.key: join(e.value as List<dynamic>, close: true),
    };
    final roadJson = json['roads'] as Map<String, dynamic>;
    final roads = {
      for (final e in roadJson.entries)
        if (e.key != 'foot')
          e.key: join(e.value as List<dynamic>, close: false),
    };
    final foot =
        join(roadJson['foot'] as List<dynamic>? ?? const [], close: false);

    return CampusMapData._(
      size: Size(
        (json['w'] as num).toDouble(),
        (json['h'] as num).toDouble(),
      ),
      areas: areas,
      roads: roads,
      footpaths: _dashed(foot, 4, 4),
      buildings: [
        for (final b in json['buildings'] as List<dynamic>)
          MapBuilding(
            (b as Map<String, dynamic>)['id'] as String?,
            Path()..addPolygon(points(b['p'] as List<dynamic>), true),
          ),
      ],
      trees: points(json['trees'] as List<dynamic>),
      labels: [
        for (final l in json['labels'] as List<dynamic>)
          MapLabel(
            (l as Map<String, dynamic>)['t'] as String,
            Offset((l['x'] as num).toDouble(), (l['y'] as num).toDouble()),
            buildingId: l['id'] as String?,
            named: l['n'] == 1,
          ),
      ],
    );
  }

  static Path _dashed(Path source, double dash, double gap) {
    final out = Path();
    for (final metric in source.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        out.addPath(metric.extractPath(d, math.min(d + dash, metric.length)),
            Offset.zero);
      }
    }
    return out;
  }
}

/// Paints [CampusMapData] with the theme colours.
class CampusMapPainter extends CustomPainter {
  CampusMapPainter({
    required this.data,
    required this.colors,
    this.highlights = const {},
  });

  final CampusMapData data;
  final AppColors colors;
  final Map<String, MapHighlight> highlights;

  static const _roadWidths = {
    'service': (fill: 4.5, casing: 6.5),
    'minor': (fill: 8.0, casing: 10.5),
    'medium': (fill: 13.0, casing: 16.5),
  };

  (Color, Color) _highlightColors(MapHighlight h) => switch (h) {
        MapHighlight.brand => (colors.brandSubtle, colors.focus),
        MapHighlight.lost => (colors.lostSubtle, colors.lost),
        MapHighlight.found => (colors.foundSubtle, colors.found),
      };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & data.size, Paint()..color = colors.mapLand);

    final fill = Paint();
    void area(String kind, Color color) {
      final path = data.areas[kind];
      if (path != null) canvas.drawPath(path, fill..color = color);
    }

    area('parking', colors.surfaceMuted);
    area('green', colors.mapGreen);
    area('sport', colors.mapGreen);
    area('water', colors.mapWater);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final sport = data.areas['sport'];
    if (sport != null) {
      canvas.drawPath(
          sport,
          line
            ..color = colors.mapRoad
            ..strokeWidth = 1.5);
    }
    canvas.drawPath(
        data.footpaths,
        line
          ..color = colors.mapRoad
          ..strokeWidth = 2);
    for (final kind in _roadWidths.keys) {
      final path = data.roads[kind];
      if (path == null) continue;
      canvas.drawPath(
          path,
          line
            ..color = colors.borderStrong
            ..strokeWidth = _roadWidths[kind]!.casing);
    }
    for (final kind in _roadWidths.keys) {
      final path = data.roads[kind];
      if (path == null) continue;
      canvas.drawPath(
          path,
          line
            ..color = colors.mapRoad
            ..strokeWidth = _roadWidths[kind]!.fill);
    }

    canvas.drawPoints(
      ui.PointMode.points,
      data.trees,
      Paint()
        ..color = colors.mapTree
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    final outline = Paint()..style = PaintingStyle.stroke;
    for (final b in data.buildings) {
      final h = b.id == null ? null : highlights[b.id];
      if (h == null) {
        canvas.drawPath(b.path, fill..color = colors.mapBuilding);
        canvas.drawPath(
            b.path,
            outline
              ..color = colors.borderStrong
              ..strokeWidth = 0.75);
      } else {
        final (bg, stroke) = _highlightColors(h);
        canvas.drawPath(b.path, fill..color = bg);
        canvas.drawPath(
            b.path,
            outline
              ..color = stroke
              ..strokeWidth = 2);
      }
    }

    for (final label in data.labels) {
      final h = label.buildingId == null ? null : highlights[label.buildingId];
      final painter = TextPainter(
        text: TextSpan(
          text: label.text,
          style: TextStyle(
            fontFamily: 'ReadexPro',
            fontSize: label.named ? 11 : 12,
            fontWeight: FontWeight.w500,
            color: h == null ? colors.textSecondary : _highlightColors(h).$2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        label.position - Offset(painter.width / 2, painter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(CampusMapPainter old) =>
      old.data != data ||
      old.colors != colors ||
      !mapEquals(old.highlights, highlights);
}
