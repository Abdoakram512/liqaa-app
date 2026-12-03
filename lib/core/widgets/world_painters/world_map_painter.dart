import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Normalized anchor positions for the 6 connected free-practice locations.
class WorldMapAnchor {
  final String regionId;
  final Offset normalized;

  const WorldMapAnchor(this.regionId, this.normalized);
}

const List<WorldMapAnchor> kWorldMapAnchors = [
  WorldMapAnchor('yasser_home', Offset(0.50, 0.84)),
  WorldMapAnchor('sound_garden', Offset(0.24, 0.67)),
  WorldMapAnchor('animal_forest', Offset(0.75, 0.54)),
  WorldMapAnchor('word_island', Offset(0.28, 0.40)),
  WorldMapAnchor('story_city', Offset(0.74, 0.27)),
  WorldMapAnchor('hero_castle', Offset(0.49, 0.13)),
];

/// Coordinates for the 4 structured stations aligned with Page 26
/// (`ملخص درجات الوعي الصوتي أو الفونولوجي`):
/// - `subscale_1` -> `تعرف الكلمة وتمييز الأصوات` (active)
/// - `subscale_2` -> `الوعي بالمقاطع` (coming soon)
/// - `subscale_3` -> `الوعي بالسجع والجناس` (coming soon)
/// - `subscale_4` -> `الوعي الفونيمي` (coming soon, upper cloud island)
class InstrumentMapStationAnchor {
  final String stationId;
  final Offset normalized;
  final bool isAvailable;

  const InstrumentMapStationAnchor({
    required this.stationId,
    required this.normalized,
    required this.isAvailable,
  });
}

const List<InstrumentMapStationAnchor> kInstrumentMapStations = [
  InstrumentMapStationAnchor(
    stationId: 'subscale_1',
    normalized: Offset(0.38, 0.80),
    isAvailable: true,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_2',
    normalized: Offset(0.66, 0.62),
    isAvailable: false,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_3',
    normalized: Offset(0.34, 0.45),
    isAvailable: false,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_4',
    normalized: Offset(0.50, 0.175),
    isAvailable: false,
  ),
];

/// Living storybook terrain painter for Yasser's Illustrated World Map.
///
/// Clearly separates the two Page-26 general instrument levels with a clean
/// single-trail progression and generous quiet zones around every station:
/// - Upper Sky Realm (`0%..28.5%`): المستوى العام الثاني (الوعي الفونيمي — قريبًا)
/// - Lower Sunlit Meadow (`28.5%..100%`): المستوى العام الأول (الوعي بالكلمة)
class WorldMapTerrainPainter extends CustomPainter {
  final double shimmerPhase;
  final Set<String> completedRegions;
  final String? selectedRegionId;

  const WorldMapTerrainPainter({
    this.shimmerPhase = 0.0,
    this.completedRegions = const {},
    this.selectedRegionId,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;

    // 1. Calm gradient backdrop transitioning from twilight sky (Level 2) to sunlit meadow (Level 1)
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFEDF2FF),
            Color(0xFFF6F2FF),
            Color(0xFFFFF8E8),
            Color(0xFFEEF9E6),
            Color(0xFFE0F4D7),
          ],
          stops: [0.0, 0.27, 0.31, 0.68, 1.0],
        ).createShader(Offset.zero & size),
    );

    // 2. Gentle sun & sparse corner clouds in the upper Phonemic realm
    canvas.drawCircle(
      Offset(w * 0.12, h * 0.10),
      math.min(w, h) * 0.065,
      Paint()..color = const Color(0xFFFFE599).withValues(alpha: 0.72),
    );
    _drawCloudCluster(
      canvas,
      Offset(
        w * (0.20 + 0.02 * math.sin(shimmerPhase * math.pi * 2)),
        h * 0.17,
      ),
      0.85,
    );
    _drawCloudCluster(
      canvas,
      Offset(
        w * (0.85 - 0.02 * math.sin(shimmerPhase * math.pi * 2)),
        h * 0.13,
      ),
      0.80,
    );

    // Soft dashed horizon divider separating Level 2 (above) & Level 1 (below)
    final horizonY = h * 0.285;
    final horizonPaint = Paint()
      ..color = AppColors.secondary.withValues(alpha: 0.18)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (double x = 16; x < w - 16; x += 14) {
      canvas.drawLine(
        Offset(x, horizonY),
        Offset(math.min(x + 7, w - 16), horizonY),
        horizonPaint,
      );
    }

    // 3. Smooth rolling meadow hills anchored below Level 1 header
    final midHill = Path()
      ..moveTo(0, h * 0.42)
      ..cubicTo(w * 0.32, h * 0.36, w * 0.68, h * 0.45, w, h * 0.39)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      midHill,
      Paint()..color = const Color(0xFFE7F6DF).withValues(alpha: 0.80),
    );

    final meadowHill = Path()
      ..moveTo(0, h * 0.67)
      ..cubicTo(w * 0.34, h * 0.61, w * 0.68, h * 0.71, w, h * 0.64)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      meadowHill,
      Paint()..color = const Color(0xFFD5F0CB).withValues(alpha: 0.90),
    );

    // 4. Single clean cobblestone trail connecting: cottage -> Subscale 1 -> 2 -> 3 -> Level 2
    final pts = kInstrumentMapStations
        .map((s) => Offset(s.normalized.dx * w, s.normalized.dy * h))
        .toList(growable: false);

    final startGate = Offset(w * 0.14, h * 0.915);
    _drawCobblestoneTrail(
      canvas,
      startGate,
      pts.first,
      curveOffsetX: 28,
      lit: true,
    );

    for (int i = 0; i < pts.length - 1; i++) {
      final isSelectedOrActive =
          i == 0 || selectedRegionId == kInstrumentMapStations[i + 1].stationId;
      _drawCobblestoneTrail(
        canvas,
        pts[i],
        pts[i + 1],
        curveOffsetX: i.isEven ? 24 : -24,
        lit: isSelectedOrActive,
        misty: i >= 1,
      );
    }

    // 5. Balanced perimeter cottage & corner trees placed outside station card lanes
    _drawStoryCottage(canvas, startGate);
    _drawMiniTree(canvas, Offset(w * 0.08, h * 0.74));
    _drawMiniTree(canvas, Offset(w * 0.91, h * 0.84));
    _drawMiniTree(canvas, Offset(w * 0.91, h * 0.48));
    _drawMiniTree(canvas, Offset(w * 0.08, h * 0.39));
    _drawFlowerDotCluster(canvas, Offset(w * 0.25, h * 0.89));
  }

  void _drawCobblestoneTrail(
    Canvas canvas,
    Offset a,
    Offset b, {
    required double curveOffsetX,
    required bool lit,
    bool misty = false,
  }) {
    final ctrl = Offset((a.dx + b.dx) / 2 + curveOffsetX, (a.dy + b.dy) / 2);
    final seg = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);

    canvas.drawPath(
      seg,
      Paint()
        ..color = (misty ? const Color(0xFFDFD5EC) : const Color(0xFFE7D4B6))
            .withValues(alpha: misty ? 0.65 : 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );

    const int stones = 9;
    for (int s = 1; s < stones; s++) {
      final pos = _quadPoint(a, ctrl, b, s / stones);
      canvas.drawCircle(
        pos,
        lit ? 4.3 : 3.0,
        Paint()
          ..color = lit
              ? AppColors.primary
              : (misty ? const Color(0xFFB7A8D4) : const Color(0xFFCBB495)),
      );
    }
  }

  Offset _quadPoint(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  void _drawCloudCluster(Canvas canvas, Offset c, double scale) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.78);
    canvas.drawCircle(c, 16 * scale, paint);
    canvas.drawCircle(c.translate(-14 * scale, 4 * scale), 12 * scale, paint);
    canvas.drawCircle(c.translate(15 * scale, 4 * scale), 13 * scale, paint);
  }

  void _drawStoryCottage(Canvas canvas, Offset c) {
    final wall = Rect.fromCenter(center: c, width: 28, height: 20);
    canvas.drawRRect(
      RRect.fromRectAndRadius(wall, const Radius.circular(4)),
      Paint()..color = const Color(0xFFFFE5B8),
    );
    final roof = Path()
      ..moveTo(c.dx - 18, c.dy - 9)
      ..lineTo(c.dx, c.dy - 22)
      ..lineTo(c.dx + 18, c.dy - 9)
      ..close();
    canvas.drawPath(roof, Paint()..color = AppColors.primary);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c.translate(0, 4), width: 8, height: 11),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF8C5824),
    );
  }

  void _drawMiniTree(Canvas canvas, Offset base) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: base.translate(0, 8), width: 6, height: 14),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF9C6B43),
    );
    canvas.drawCircle(
      base.translate(0, -4),
      13,
      Paint()..color = const Color(0xFF77C98A),
    );
    canvas.drawCircle(
      base.translate(0, -4),
      13,
      Paint()
        ..color = const Color(0xFF4F9D63)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _drawFlowerDotCluster(Canvas canvas, Offset center) {
    canvas.drawCircle(center, 3.2, Paint()..color = const Color(0xFFFF8A65));
    canvas.drawCircle(
      center.translate(8, 3),
      2.6,
      Paint()..color = const Color(0xFFFFD54F),
    );
    canvas.drawCircle(
      center.translate(-6, 5),
      2.6,
      Paint()..color = const Color(0xFFF06292),
    );
  }

  @override
  bool shouldRepaint(covariant WorldMapTerrainPainter oldDelegate) {
    return oldDelegate.shimmerPhase != shimmerPhase ||
        oldDelegate.selectedRegionId != selectedRegionId ||
        oldDelegate.completedRegions.length != completedRegions.length;
  }
}
