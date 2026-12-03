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
    normalized: Offset(0.27, 0.72),
    isAvailable: true,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_2',
    normalized: Offset(0.74, 0.62),
    isAvailable: false,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_3',
    normalized: Offset(0.30, 0.48),
    isAvailable: false,
  ),
  InstrumentMapStationAnchor(
    stationId: 'subscale_4',
    normalized: Offset(0.62, 0.21),
    isAvailable: false,
  ),
];

/// Living storybook terrain painter for Yasser's Illustrated World Map.
///
/// Visually separates the two general instrument levels from Page 26:
/// 1. Lower/Mid Sunlit Meadow & Winding Stream (`الوعي بالكلمة`) with an active
///    golden cobblestone trail to `تعرف الكلمة وتمييز الأصوات` (Subscale 1).
/// 2. Upper Sunlit Cloud Plateau (`الوعي الفونيمي` — `قريبًا`).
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

    // 1. Warm sky-to-meadow parchment backdrop
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFE7F2FF),
            Color(0xFFFFF4DC),
            Color(0xFFF3FBE8),
            Color(0xFFE3F5DB),
          ],
          stops: [0.0, 0.34, 0.68, 1.0],
        ).createShader(Offset.zero & size),
    );

    // 2. Soft sunlit upper glow & drifting clouds in the Phonemic Cloud Realm
    canvas.drawCircle(
      Offset(w * 0.16, h * 0.11),
      math.min(w, h) * 0.09,
      Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.72),
    );
    _drawCloudCluster(
      canvas,
      Offset(
        w * (0.24 + 0.03 * math.sin(shimmerPhase * math.pi * 2)),
        h * 0.16,
      ),
      1.0,
    );
    _drawCloudCluster(
      canvas,
      Offset(
        w * (0.82 - 0.025 * math.sin(shimmerPhase * math.pi * 2)),
        h * 0.12,
      ),
      0.85,
    );

    // Elevated lavender/cloud island plateau for Region 2 (الوعي الفونيمي)
    final phonemicIsland = Path()
      ..moveTo(w * 0.14, h * 0.25)
      ..quadraticBezierTo(w * 0.50, h * 0.08, w * 0.90, h * 0.24)
      ..quadraticBezierTo(w * 0.78, h * 0.36, w * 0.50, h * 0.34)
      ..quadraticBezierTo(w * 0.24, h * 0.35, w * 0.14, h * 0.25)
      ..close();
    canvas.drawPath(
      phonemicIsland,
      Paint()..color = AppColors.worldCastleSoft.withValues(alpha: 0.85),
    );
    canvas.drawPath(
      phonemicIsland,
      Paint()
        ..color = AppColors.secondary.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // 3. Distant sage hills & warm foreground sunlit meadow for Region 1 (الوعي بالكلمة)
    final midHill = Path()
      ..moveTo(0, h * 0.44)
      ..cubicTo(w * 0.30, h * 0.35, w * 0.68, h * 0.48, w, h * 0.40)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      midHill,
      Paint()..color = const Color(0xFFE7F6DF).withValues(alpha: 0.88),
    );

    final meadowHill = Path()
      ..moveTo(0, h * 0.64)
      ..cubicTo(w * 0.35, h * 0.55, w * 0.66, h * 0.70, w, h * 0.60)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      meadowHill,
      Paint()..color = const Color(0xFFD5F0CB).withValues(alpha: 0.92),
    );

    // 4. Winding crystal stream separating Word Awareness meadows & bridge crossing
    final riverPath = Path()
      ..moveTo(-24, h * 0.55)
      ..cubicTo(w * 0.34, h * 0.61, w * 0.62, h * 0.42, w + 24, h * 0.51);
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = AppColors.accentSky.withValues(alpha: 0.26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      riverPath,
      Paint()
        ..color = Colors.white.withValues(
          alpha: 0.42 + 0.18 * math.sin(shimmerPhase * math.pi * 2),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    // Illustrated wooden bridge spanning the stream
    final bridgeCenter = Offset(w * 0.51, h * 0.515);
    final bridgeRect = Rect.fromCenter(
      center: bridgeCenter,
      width: 48,
      height: 22,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bridgeRect, const Radius.circular(6)),
      Paint()..color = const Color(0xFFD69A56),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bridgeRect, const Radius.circular(6)),
      Paint()
        ..color = const Color(0xFF8C5824)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 5. Path network connecting stations 1 -> 2 -> 3 -> 4
    final pts = kInstrumentMapStations
        .map((s) => Offset(s.normalized.dx * w, s.normalized.dy * h))
        .toList(growable: false);

    // Entrance trail to Station 1
    final startPt = Offset(w * 0.52, h * 0.87);
    _drawCobblestoneTrail(
      canvas,
      startPt,
      pts.first,
      curveOffsetX: -36,
      lit: true,
    );

    for (int i = 0; i < pts.length - 1; i++) {
      final isSelectedOrActive =
          i == 0 || selectedRegionId == kInstrumentMapStations[i + 1].stationId;
      _drawCobblestoneTrail(
        canvas,
        pts[i],
        pts[i + 1],
        curveOffsetX: i.isEven ? 34 : -34,
        lit: isSelectedOrActive,
        misty: i >= 1,
      );
    }

    // 6. Storybook cottage near start gate + trees & flower clusters
    _drawStoryCottage(canvas, Offset(w * 0.56, h * 0.87));
    _drawMiniTree(canvas, Offset(w * 0.11, h * 0.81));
    _drawMiniTree(canvas, Offset(w * 0.88, h * 0.78));
    _drawMiniTree(canvas, Offset(w * 0.88, h * 0.45));
    _drawMiniTree(canvas, Offset(w * 0.11, h * 0.39));
    _drawFlowerDotCluster(canvas, Offset(w * 0.40, h * 0.79));
    _drawFlowerDotCluster(canvas, Offset(w * 0.78, h * 0.73));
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
