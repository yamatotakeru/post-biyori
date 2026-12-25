// Generates original app icons (Android legacy, Android Adaptive, iOS, Play Store)
// and splash assets directly from the app's original CustomPainter mailbox artwork.
//
// Usage:
//   flutter test tools/generate_brand_assets.dart
//
// Note: Uses only pure geometric Canvas paths (zero third-party images or emoji fonts).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

// Sunny Pop palette from lib/theme/pop_theme.dart
const _kSkyTop = Color(0xFFD6F1FF);
const _kSkyMid = Color(0xFFFFF8EC);
const _kSkyBottom = Color(0xFFFFEED6);
const _kInk = Color(0xFF2D2638);
const _kPostBody = Color(0xFFFF6B57);
const _kPostPole = Color(0xFF5B6275);
const _kSecondary = Color(0xFFFFD95A);
const _kFlagHead = Color(0xFFFF4F8B);
const _kAccent = Color(0xFF4CC9B0);
const _kHill1 = Color(0xFFA8E6CF);
const _kHill2 = Color(0xFF7FD8BE);
const _kEnvelope = Color(0xFFFFFDF7);
const _kEnvelopeFlap = Color(0xFFFFE59E);

/// Draws the sky gradient, drifting clouds, and layered pastel hills
/// in a normalized 260x260 coordinate space.
void _drawSceneBackground(Canvas canvas, {bool adaptiveSafeHills = false}) {
  // Sky gradient
  final bgRect = const Rect.fromLTWH(0, 0, 260, 260);
  canvas.drawRect(
    bgRect,
    Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(0, 260),
        const [_kSkyTop, _kSkyMid, _kSkyBottom],
        const [0.0, 0.56, 1.0],
      ),
  );

  // Soft sunny halo behind the mailbox
  canvas.drawCircle(
    const Offset(130, 126),
    78,
    Paint()..color = _kSecondary.withValues(alpha: 0.28),
  );

  // Fluffy clouds (pure ovals)
  final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.92);
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(48, 48), width: 52, height: 26),
    cloudPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(66, 42), width: 38, height: 28),
    cloudPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(214, 58), width: 48, height: 24),
    cloudPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(196, 53), width: 34, height: 24),
    cloudPaint,
  );

  // Layered pastel hills at the bottom
  final hillY1 = adaptiveSafeHills ? 228.0 : 242.0;
  final hillY2 = adaptiveSafeHills ? 240.0 : 254.0;
  canvas.drawOval(
    Rect.fromCenter(center: Offset(112, hillY1), width: 310, height: 100),
    Paint()..color = _kHill1,
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(172, hillY2), width: 260, height: 86),
    Paint()..color = _kHill2,
  );
}

/// Draws a 4-point sparkle star using pure Bezier curves.
void _drawSparkle(Canvas canvas, Offset center, double radius, Color fill) {
  final inner = radius * 0.28;
  final path = Path()
    ..moveTo(center.dx, center.dy - radius)
    ..quadraticBezierTo(center.dx + inner * 0.4, center.dy - inner * 0.4,
        center.dx + radius, center.dy)
    ..quadraticBezierTo(center.dx + inner * 0.4, center.dy + inner * 0.4,
        center.dx, center.dy + radius)
    ..quadraticBezierTo(center.dx - inner * 0.4, center.dy + inner * 0.4,
        center.dx - radius, center.dy)
    ..quadraticBezierTo(center.dx - inner * 0.4, center.dy - inner * 0.4,
        center.dx, center.dy - radius)
    ..close();

  canvas.drawPath(path, Paint()..color = fill);
  canvas.drawPath(
    path,
    Paint()
      ..color = _kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round,
  );
}

/// Draws a small geometric heart stamp emblem (zero emoji fonts).
void _drawTinyHeart(Canvas canvas, Offset center, double size, Color color) {
  final s = size / 2;
  final path = Path()
    ..moveTo(center.dx, center.dy + s * 0.85)
    ..cubicTo(
      center.dx - s * 1.3,
      center.dy + s * 0.1,
      center.dx - s * 1.15,
      center.dy - s * 0.95,
      center.dx,
      center.dy - s * 0.25,
    )
    ..cubicTo(
      center.dx + s * 1.15,
      center.dy - s * 0.95,
      center.dx + s * 1.3,
      center.dy + s * 0.1,
      center.dx,
      center.dy + s * 0.85,
    )
    ..close();
  canvas.drawPath(path, Paint()..color = color);
}

/// Draws the original Post Biyori mailbox character (pole, upright flag,
/// coral body, smiling face, mail slot, peeking letter, and sparkles)
/// in a normalized 260x260 coordinate space.
void _drawMailboxForeground(
  Canvas canvas, {
  bool includeMiniHill = false,
  bool includeSparkles = true,
}) {
  Paint inkStroke(double width) => Paint()
    ..color = _kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  // Optional mini hill base (used for splash logo on plain background)
  if (includeMiniHill) {
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(130, 224), width: 196, height: 36),
      Paint()..color = _kHill1,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(150, 228), width: 132, height: 26),
      Paint()..color = _kHill2,
    );
  }

  // 1. Mailbox Pole
  final poleRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(114, 158, 32, 70),
    const Radius.circular(10),
  );
  canvas.drawRRect(poleRect, Paint()..color = _kPostPole);
  canvas.drawRRect(poleRect, inkStroke(4.6));
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(121, 164, 7, 56),
      const Radius.circular(3.5),
    ),
    Paint()..color = Colors.white.withValues(alpha: 0.28),
  );

  // 2. Upright Flag (same design as mailbox_illustration.dart, shifted slightly right for crisp visibility)
  canvas.save();
  canvas.translate(194, 124);
  canvas.rotate(0.08);
  final flagStick = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-4.5, -66, 10, 70),
    const Radius.circular(5),
  );
  canvas.drawRRect(flagStick, Paint()..color = _kSecondary);
  canvas.drawRRect(flagStick, inkStroke(3.8));

  final flagHead = RRect.fromRectAndRadius(
    const Rect.fromLTWH(2, -66, 38, 28),
    const Radius.circular(7),
  );
  canvas.drawRRect(flagHead, Paint()..color = _kFlagHead);
  canvas.drawRRect(flagHead, inkStroke(3.8));

  canvas.drawCircle(Offset.zero, 7.5, Paint()..color = Colors.white);
  canvas.drawCircle(Offset.zero, 7.5, inkStroke(3.6));
  canvas.restore();

  // 3. Mailbox Body
  final bodyPath = Path()
    ..moveTo(64, 102)
    ..cubicTo(64, 62, 93, 49, 130, 49)
    ..cubicTo(167, 49, 196, 62, 196, 102)
    ..lineTo(196, 162)
    ..quadraticBezierTo(196, 174, 184, 174)
    ..lineTo(76, 174)
    ..quadraticBezierTo(64, 174, 64, 162)
    ..close();

  canvas.drawPath(bodyPath, Paint()..color = _kPostBody);
  canvas.drawPath(bodyPath, inkStroke(5.0));

  // Gloss highlight on top-left curve
  final glossPath = Path()
    ..moveTo(81, 91)
    ..cubicTo(83, 72, 98, 63, 117, 61);
  canvas.drawPath(
    glossPath,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round,
  );

  // Cute Face (eyes, smile, and soft rosy cheeks)
  final cheekPaint = Paint()..color = const Color(0xFFFF9BB0).withValues(alpha: 0.55);
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(92, 152), width: 15, height: 9),
    cheekPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(center: const Offset(168, 152), width: 15, height: 9),
    cheekPaint,
  );

  final dotPaint = Paint()..color = _kInk;
  canvas.drawCircle(const Offset(104, 144), 4.4, dotPaint);
  canvas.drawCircle(const Offset(156, 144), 4.4, dotPaint);
  // Tiny eye highlights
  canvas.drawCircle(const Offset(102.5, 142.5), 1.4, Paint()..color = Colors.white);
  canvas.drawCircle(const Offset(154.5, 142.5), 1.4, Paint()..color = Colors.white);

  final smilePath = Path()
    ..moveTo(121, 148)
    ..quadraticBezierTo(130, 157, 139, 148);
  canvas.drawPath(smilePath, inkStroke(3.8));

  // Mail Slot
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(83, 104, 94, 22),
      const Radius.circular(11),
    ),
    Paint()..color = _kInk,
  );

  // 4. Peeking Envelope (slightly tilted for playful pop charm)
  canvas.save();
  canvas.translate(130, 106);
  canvas.rotate(-0.07);
  canvas.translate(-130, -106);

  final envRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(89, 68, 82, 50),
    const Radius.circular(9),
  );
  canvas.drawRRect(envRect, Paint()..color = _kEnvelope);
  canvas.drawRRect(envRect, inkStroke(3.8));

  final flapPath = Path()
    ..moveTo(92, 72)
    ..lineTo(130, 100)
    ..lineTo(168, 72);
  canvas.drawPath(flapPath, Paint()..color = _kEnvelopeFlap);
  canvas.drawPath(flapPath, inkStroke(3.0));

  final stampRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(146, 75, 18, 18),
    const Radius.circular(4.5),
  );
  canvas.drawRRect(stampRect, Paint()..color = _kAccent);
  canvas.drawRRect(stampRect, inkStroke(2.2));
  _drawTinyHeart(canvas, const Offset(155, 84.5), 9.5, Colors.white);

  canvas.restore();

  // 5. Sparkles (pure geometric vector stars)
  if (includeSparkles) {
    _drawSparkle(canvas, const Offset(44, 86), 13.5, _kSecondary);
    _drawSparkle(canvas, const Offset(216, 136), 11.0, Colors.white);
  }
}

/// Draws a clean monochrome white silhouette for Android 13+ themed icons.
void _drawMailboxMonochrome(Canvas canvas) {
  final solid = Paint()..color = Colors.white;
  final cut = Paint()..blendMode = BlendMode.clear;
  final cutStroke = Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  // Pole
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(114, 158, 32, 68),
      const Radius.circular(10),
    ),
    solid,
  );

  // Flag
  canvas.save();
  canvas.translate(194, 124);
  canvas.rotate(0.08);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4.5, -66, 10, 70),
      const Radius.circular(5),
    ),
    solid,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, -66, 38, 28),
      const Radius.circular(7),
    ),
    solid,
  );
  canvas.restore();

  // Mailbox body
  final bodyPath = Path()
    ..moveTo(64, 102)
    ..cubicTo(64, 62, 93, 49, 130, 49)
    ..cubicTo(167, 49, 196, 62, 196, 102)
    ..lineTo(196, 162)
    ..quadraticBezierTo(196, 174, 184, 174)
    ..lineTo(76, 174)
    ..quadraticBezierTo(64, 174, 64, 162)
    ..close();
  canvas.drawPath(bodyPath, solid);

  // Cutout slot, face, and envelope lines for crisp readability
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(83, 104, 94, 22),
      const Radius.circular(11),
    ),
    cut,
  );

  // Envelope silhouette rising from the slot
  canvas.save();
  canvas.translate(130, 106);
  canvas.rotate(-0.07);
  canvas.translate(-130, -106);
  final envRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(89, 68, 82, 50),
    const Radius.circular(9),
  );
  canvas.drawRRect(envRRect.inflate(3.5), cut);
  canvas.drawRRect(envRRect, solid);
  final flap = Path()
    ..moveTo(92, 73)
    ..lineTo(130, 100)
    ..lineTo(168, 73);
  canvas.drawPath(flap, cutStroke..strokeWidth = 4.2);
  canvas.restore();

  // Eyes & smile cutouts
  canvas.drawCircle(const Offset(104, 144), 5.0, cut);
  canvas.drawCircle(const Offset(156, 144), 5.0, cut);
  final smile = Path()
    ..moveTo(120, 148)
    ..quadraticBezierTo(130, 158, 140, 148);
  canvas.drawPath(smile, cutStroke..strokeWidth = 4.6);
}

Future<void> _renderToPng({
  required String path,
  required int width,
  required int height,
  required void Function(Canvas canvas, Size size) painter,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(
    recorder,
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  painter(canvas, Size(width.toDouble(), height.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();

  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(byteData!.buffer.asUint8List());
}

void _paintFullIcon(Canvas canvas, Size size) {
  canvas.save();
  canvas.scale(size.width / 260, size.height / 260);
  _drawSceneBackground(canvas);
  // Slight scale-up & optical centering accounting for the right-side flag
  canvas.save();
  canvas.translate(124, 134);
  canvas.scale(1.04);
  canvas.translate(-130, -138);
  _drawMailboxForeground(canvas, includeSparkles: true);
  canvas.restore();
  canvas.restore();
}

void _paintAdaptiveBackground(Canvas canvas, Size size) {
  canvas.save();
  canvas.scale(size.width / 260, size.height / 260);
  _drawSceneBackground(canvas, adaptiveSafeHills: true);
  canvas.restore();
}

void _paintAdaptiveForeground(Canvas canvas, Size size) {
  // Android Adaptive Icon safe zone is the inner 66/108 (~61%) circle.
  // Scaling mailbox content to ~0.62 and shifting slightly left centers the
  // character + upright flag optically inside circular & squircle masks.
  canvas.save();
  canvas.scale(size.width / 260, size.height / 260);
  canvas.translate(126, 133);
  canvas.scale(0.62);
  canvas.translate(-130, -138);
  _drawMailboxForeground(canvas, includeSparkles: true);
  canvas.restore();
}

void _paintAdaptiveMonochrome(Canvas canvas, Size size) {
  canvas.save();
  canvas.scale(size.width / 260, size.height / 260);
  canvas.saveLayer(const Rect.fromLTWH(0, 0, 260, 260), Paint());
  canvas.translate(126, 133);
  canvas.scale(0.60);
  canvas.translate(-130, -138);
  _drawMailboxMonochrome(canvas);
  canvas.restore();
  canvas.restore();
}

void _paintSplashLogo(Canvas canvas, Size size, {required double contentScale}) {
  // Transparent background with a cheerful soft-tinted circular badge + mailbox
  canvas.save();
  canvas.scale(size.width / 260, size.height / 260);
  canvas.translate(130, 130);
  canvas.scale(contentScale);
  canvas.translate(-130, -130);

  // Soft sunny halo circle behind the mailbox
  canvas.drawCircle(
    const Offset(130, 132),
    108,
    Paint()..color = _kSkyTop.withValues(alpha: 0.72),
  );
  canvas.drawCircle(
    const Offset(130, 132),
    84,
    Paint()..color = _kSecondary.withValues(alpha: 0.32),
  );

  canvas.save();
  canvas.translate(130, 134);
  canvas.scale(0.92);
  canvas.translate(-130, -138);
  _drawMailboxForeground(canvas, includeMiniHill: true, includeSparkles: true);
  canvas.restore();

  canvas.restore();
}

void _paintFeatureGraphic(Canvas canvas, Size size) {
  // 1024x500 Play Store Feature Graphic (pure vector art, no text fonts needed)
  final w = size.width;
  final h = size.height;
  canvas.drawRect(
    Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        const [_kSkyTop, _kSkyMid, _kSkyBottom],
        const [0.0, 0.58, 1.0],
      ),
  );

  // Clouds
  final cloud = Paint()..color = Colors.white.withValues(alpha: 0.9);
  for (final c in const [
    (150.0, 105.0, 130.0, 56.0),
    (195.0, 92.0, 90.0, 62.0),
    (835.0, 115.0, 140.0, 56.0),
    (785.0, 102.0, 92.0, 58.0),
    (360.0, 74.0, 84.0, 38.0),
  ]) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.$1, c.$2), width: c.$3, height: c.$4),
      cloud,
    );
  }

  // Rolling hills
  canvas.drawOval(
    Rect.fromCenter(center: Offset(w * 0.32, h + 30), width: 920, height: 260),
    Paint()..color = _kHill1,
  );
  canvas.drawOval(
    Rect.fromCenter(center: Offset(w * 0.75, h + 50), width: 820, height: 240),
    Paint()..color = _kHill2,
  );

  // Sunny glow behind central mailbox
  canvas.drawCircle(
    Offset(w * 0.5, h * 0.48),
    185,
    Paint()..color = _kSecondary.withValues(alpha: 0.30),
  );

  // Floating decorative envelopes left & right
  void drawFloatingEnvelope(Offset pos, double angle, Color body, Color flap, Color stamp) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);
    final ink = Paint()
      ..color = _kInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeJoin = StrokeJoin.round;
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-54, -34, 108, 68),
      const Radius.circular(12),
    );
    canvas.drawRRect(rect, Paint()..color = body);
    canvas.drawRRect(rect, ink);
    final fp = Path()
      ..moveTo(-50, -30)
      ..lineTo(0, 8)
      ..lineTo(50, -30);
    canvas.drawPath(fp, Paint()..color = flap);
    canvas.drawPath(fp, ink..strokeWidth = 4.0);
    final sr = RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, -24, 20, 20),
      const Radius.circular(5),
    );
    canvas.drawRRect(sr, Paint()..color = stamp);
    canvas.drawRRect(sr, ink..strokeWidth = 2.6);
    canvas.restore();
  }

  drawFloatingEnvelope(
    const Offset(215, 255),
    -0.18,
    _kEnvelope,
    const Color(0xFFFFC2D4),
    _kFlagHead,
  );
  drawFloatingEnvelope(
    const Offset(810, 240),
    0.16,
    _kEnvelope,
    const Color(0xFFB5F0E3),
    _kAccent,
  );

  // Central mailbox character
  canvas.save();
  canvas.translate(w * 0.5, h * 0.52);
  canvas.scale(1.62);
  canvas.translate(-130, -138);
  _drawMailboxForeground(canvas, includeSparkles: true);
  canvas.restore();

  // Extra sparkles
  _drawSparkle(canvas, const Offset(320, 155), 16, _kSecondary);
  _drawSparkle(canvas, const Offset(710, 150), 14, _kSecondary);
  _drawSparkle(canvas, const Offset(135, 345), 12, Colors.white);
  _drawSparkle(canvas, const Offset(895, 330), 13, Colors.white);
}

void main() {
  test('Generate all original brand icons and splash assets', () async {
    // 1. Store & Master Icons
    await _renderToPng(
      path: 'assets/branding/app_icon_1024.png',
      width: 1024,
      height: 1024,
      painter: _paintFullIcon,
    );
    await _renderToPng(
      path: 'assets/branding/app_icon_512.png',
      width: 512,
      height: 512,
      painter: _paintFullIcon,
    );
    await _renderToPng(
      path: 'assets/branding/feature_graphic_1024x500.png',
      width: 1024,
      height: 500,
      painter: _paintFeatureGraphic,
    );

    // 2. Android Legacy Launcher Icons (48dp base)
    const androidLegacySizes = {
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    for (final entry in androidLegacySizes.entries) {
      await _renderToPng(
        path: 'android/app/src/main/res/mipmap-${entry.key}/ic_launcher.png',
        width: entry.value,
        height: entry.value,
        painter: _paintFullIcon,
      );
    }

    // 3. Android Adaptive Icon Layers (108dp base)
    const androidAdaptiveSizes = {
      'mdpi': 108,
      'hdpi': 162,
      'xhdpi': 216,
      'xxhdpi': 324,
      'xxxhdpi': 432,
    };
    for (final entry in androidAdaptiveSizes.entries) {
      final dir = 'android/app/src/main/res/drawable-${entry.key}';
      await _renderToPng(
        path: '$dir/ic_launcher_background.png',
        width: entry.value,
        height: entry.value,
        painter: _paintAdaptiveBackground,
      );
      await _renderToPng(
        path: '$dir/ic_launcher_foreground.png',
        width: entry.value,
        height: entry.value,
        painter: _paintAdaptiveForeground,
      );
      await _renderToPng(
        path: '$dir/ic_launcher_monochrome.png',
        width: entry.value,
        height: entry.value,
        painter: _paintAdaptiveMonochrome,
      );
    }

    // 4. Android Splash Logos
    // Legacy splash logo (centered on warm cream background)
    const splashLegacySizes = {
      'mdpi': 160,
      'hdpi': 240,
      'xhdpi': 320,
      'xxhdpi': 480,
      'xxxhdpi': 640,
    };
    for (final entry in splashLegacySizes.entries) {
      await _renderToPng(
        path: 'android/app/src/main/res/drawable-${entry.key}/splash_logo.png',
        width: entry.value,
        height: entry.value,
        painter: (c, s) => _paintSplashLogo(c, s, contentScale: 0.88),
      );
    }

    // Android 12+ SplashScreen icon (inner 160dp circle of 288dp canvas = ~0.55)
    await _renderToPng(
      path: 'android/app/src/main/res/drawable-xxxhdpi/splash_logo_android12.png',
      width: 576,
      height: 576,
      painter: (c, s) => _paintSplashLogo(c, s, contentScale: 0.54),
    );

    // 5. iOS AppIcon.appiconset
    const iosIcons = {
      'Icon-App-20x20@1x.png': 20,
      'Icon-App-20x20@2x.png': 40,
      'Icon-App-20x20@3x.png': 60,
      'Icon-App-29x29@1x.png': 29,
      'Icon-App-29x29@2x.png': 58,
      'Icon-App-29x29@3x.png': 87,
      'Icon-App-40x40@1x.png': 40,
      'Icon-App-40x40@2x.png': 80,
      'Icon-App-40x40@3x.png': 120,
      'Icon-App-60x60@2x.png': 120,
      'Icon-App-60x60@3x.png': 180,
      'Icon-App-76x76@1x.png': 76,
      'Icon-App-76x76@2x.png': 152,
      'Icon-App-83.5x83.5@2x.png': 167,
      'Icon-App-1024x1024@1x.png': 1024,
    };
    for (final entry in iosIcons.entries) {
      await _renderToPng(
        path: 'ios/Runner/Assets.xcassets/AppIcon.appiconset/${entry.key}',
        width: entry.value,
        height: entry.value,
        painter: _paintFullIcon,
      );
    }

    expect(File('assets/branding/app_icon_512.png').existsSync(), isTrue);
    expect(
      File('android/app/src/main/res/drawable-xxxhdpi/ic_launcher_foreground.png')
          .existsSync(),
      isTrue,
    );
  });
}
