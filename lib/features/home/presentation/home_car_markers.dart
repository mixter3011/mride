import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mride/features/home/presentation/home_ride_items.dart';
import 'package:mride/shared/themes/shad_theme.dart';

/// Maximum number of ride markers that receive an idle pulse animation.
const int maxAnimatedCarMarkers = 20;

/// Pure data specification for a ride's car marker and time chip on Home.
class CarMarkerSpec {
  const CarMarkerSpec({
    required this.rideId,
    required this.position,
    required this.headingDeg,
    required this.timeChipLabel,
    required this.isOwn,
    required this.isSelected,
    required this.isAnimated,
    this.role,
  });

  final int rideId;
  final LatLng position;
  final double headingDeg;
  final String timeChipLabel;
  final bool isOwn;
  final bool isSelected;
  final bool isAnimated;
  final HomeRideRole? role;

  String get carMarkerId => 'ride_car_$rideId';
  String get chipMarkerId => 'ride_chip_$rideId';
  String get pulseCircleId => 'ride_pulse_$rideId';
}

/// Normalizes a bearing in degrees into [0, 360).
double normalizeHeadingDeg(double? headingDeg) {
  if (headingDeg == null || headingDeg.isNaN || headingDeg.isInfinite) {
    return 0.0;
  }
  final normalized = headingDeg % 360.0;
  return normalized < 0 ? normalized + 360.0 : normalized;
}

/// Formats a compact time chip label such as "08:25 AM".
String formatMarkerTimeChip(DateTime timestamp) {
  final local = timestamp.toLocal();
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '$hour12:$minute $period';
}

/// Maps ordered [HomeRideItem]s into [CarMarkerSpec]s.
///
/// Only the first [maxAnimatedCarMarkers] items are marked animated (or none
/// when [animationsDisabled] is true).
List<CarMarkerSpec> buildCarMarkerSpecs({
  required List<HomeRideItem> items,
  required int? selectedRideId,
  bool animationsDisabled = false,
  int maxAnimated = maxAnimatedCarMarkers,
}) {
  final specs = <CarMarkerSpec>[];
  var animatedCount = 0;

  for (final item in items) {
    final ride = item.data.ride;
    final canAnimate = !animationsDisabled && animatedCount < maxAnimated;
    if (canAnimate) {
      animatedCount++;
    }
    specs.add(
      CarMarkerSpec(
        rideId: item.id,
        position: LatLng(ride.fromLatitude, ride.fromLongitude),
        headingDeg: normalizeHeadingDeg(item.data.headingDeg),
        timeChipLabel: formatMarkerTimeChip(ride.departureTime),
        isOwn: item.isOwn,
        isSelected: item.id == selectedRideId,
        isAnimated: canAnimate,
        role: item.role,
      ),
    );
  }
  return specs;
}

/// Builds subtle idle-pulse [Circle]s for animated markers (at most
/// [maxAnimatedCarMarkers]). [pulseStep] cycles through 0..3.
Set<Circle> buildIdlePulseCircles({
  required List<CarMarkerSpec> specs,
  required StitchPalette palette,
  required int pulseStep,
}) {
  const radii = <double>[70, 95, 120, 95];
  const alphas = <double>[0.18, 0.13, 0.08, 0.13];
  final step = pulseStep.abs() % radii.length;

  final circles = <Circle>{};
  for (final spec in specs) {
    if (!spec.isAnimated) continue;
    final baseColor = spec.isSelected || spec.isOwn
        ? palette[StitchColor.primary]
        : palette[StitchColor.secondary];
    circles.add(
      Circle(
        circleId: CircleId(spec.pulseCircleId),
        center: spec.position,
        radius: spec.isSelected ? radii[step] + 20 : radii[step],
        fillColor: baseColor.withValues(
          alpha: spec.isSelected ? alphas[step] + 0.06 : alphas[step],
        ),
        strokeColor: baseColor.withValues(alpha: 0.25),
        strokeWidth: 1,
      ),
    );
  }
  return circles;
}

/// Builds rotated car markers and non-rotated time-chip markers using cached
/// vector-rendered bitmaps.
class HomeCarMarkerRenderer {
  final Map<String, BitmapDescriptor> _cache = {};

  Future<Set<Marker>> buildMarkers({
    required List<CarMarkerSpec> specs,
    required StitchPalette palette,
    required double pixelRatio,
    required ValueChanged<int> onRideTap,
  }) async {
    final markers = <Marker>{};
    final dpr = pixelRatio.clamp(1.0, 3.0);

    for (final spec in specs) {
      final carIcon = await _carBitmap(
        palette: palette,
        isSelected: spec.isSelected,
        isOwn: spec.isOwn,
        dpr: dpr,
      );
      final chipIcon = await _timeChipBitmap(
        label: spec.timeChipLabel,
        palette: palette,
        isSelected: spec.isSelected,
        isOwn: spec.isOwn,
        dpr: dpr,
      );

      final zIndex = spec.isSelected
          ? 20.0
          : spec.isOwn
          ? 12.0
          : 5.0;

      markers.add(
        Marker(
          markerId: MarkerId(spec.carMarkerId),
          position: spec.position,
          rotation: spec.headingDeg,
          flat: true,
          anchor: const Offset(0.5, 0.5),
          icon: carIcon,
          zIndexInt: zIndex.toInt(),
          onTap: () => onRideTap(spec.rideId),
        ),
      );

      markers.add(
        Marker(
          markerId: MarkerId(spec.chipMarkerId),
          position: spec.position,
          anchor: const Offset(0.5, 1.85),
          icon: chipIcon,
          zIndexInt: (zIndex + 1).toInt(),
          onTap: () => onRideTap(spec.rideId),
        ),
      );
    }

    return markers;
  }

  Future<BitmapDescriptor> _carBitmap({
    required StitchPalette palette,
    required bool isSelected,
    required bool isOwn,
    required double dpr,
  }) async {
    final key =
        'car_${palette.brightness.name}_${isSelected}_${isOwn}_${dpr.toStringAsFixed(1)}';
    final cached = _cache[key];
    if (cached != null) return cached;

    const logicalSize = 40.0;
    final px = (logicalSize * dpr).round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr);

    final bgColor = isSelected
        ? palette[StitchColor.primary]
        : isOwn
        ? palette[StitchColor.secondaryContainer]
        : palette[StitchColor.surfaceContainerLowest];
    final fgColor = isSelected
        ? palette[StitchColor.onPrimary]
        : isOwn
        ? palette[StitchColor.onSecondaryContainer]
        : palette[StitchColor.primary];
    final borderColor = isSelected
        ? palette[StitchColor.onPrimary]
        : palette[StitchColor.primary];

    const center = Offset(logicalSize / 2, logicalSize / 2);
    canvas.drawCircle(center, 17, Paint()..color = bgColor);
    canvas.drawCircle(
      center,
      17,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 2.5 : 1.5,
    );

    // Top-down car silhouette facing North (0 deg); Google Maps rotates it by headingDeg.
    final bodyRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(13.5, 10.0, 13.0, 20.0),
      const Radius.circular(4.5),
    );
    canvas.drawRRect(bodyRect, Paint()..color = fgColor);

    final windshield = RRect.fromRectAndRadius(
      const Rect.fromLTWH(15.5, 13.0, 9.0, 4.5),
      const Radius.circular(2.0),
    );
    canvas.drawRRect(
      windshield,
      Paint()..color = bgColor.withValues(alpha: 0.85),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(px, px);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    final descriptor = byteData == null
        ? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure)
        : BitmapDescriptor.bytes(
            byteData.buffer.asUint8List(),
            imagePixelRatio: dpr,
          );
    _cache[key] = descriptor;
    return descriptor;
  }

  Future<BitmapDescriptor> _timeChipBitmap({
    required String label,
    required StitchPalette palette,
    required bool isSelected,
    required bool isOwn,
    required double dpr,
  }) async {
    final key =
        'chip_${label}_${palette.brightness.name}_${isSelected}_${isOwn}_${dpr.toStringAsFixed(1)}';
    final cached = _cache[key];
    if (cached != null) return cached;

    final bgColor = isSelected
        ? palette[StitchColor.primary]
        : isOwn
        ? palette[StitchColor.secondaryContainer]
        : palette[StitchColor.surfaceContainerLowest];
    final fgColor = isSelected
        ? palette[StitchColor.onPrimary]
        : isOwn
        ? palette[StitchColor.onSecondaryContainer]
        : palette[StitchColor.onSurface];
    final borderColor = isSelected
        ? palette[StitchColor.primary]
        : palette[StitchColor.outlineVariant];

    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: StitchText.caption.copyWith(
          color: fgColor,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    const padH = 8.0;
    const padV = 4.0;
    final logicalW = painter.width + padH * 2;
    final logicalH = painter.height + padV * 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr);

    final pill = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, logicalW - 1, logicalH - 1),
      Radius.circular(logicalH / 2),
    );
    canvas.drawRRect(pill, Paint()..color = bgColor);
    canvas.drawRRect(
      pill,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    painter.paint(canvas, const Offset(padH, padV));

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (logicalW * dpr).ceil(),
      (logicalH * dpr).ceil(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    final descriptor = byteData == null
        ? BitmapDescriptor.defaultMarker
        : BitmapDescriptor.bytes(
            byteData.buffer.asUint8List(),
            imagePixelRatio: dpr,
          );
    _cache[key] = descriptor;
    return descriptor;
  }

  void clearCache() => _cache.clear();
}
