import 'package:material_ui/material_ui.dart';

import '../models/letter.dart';
import '../theme/pop_theme.dart';

/// Renders either a remote AI-generated image (from Google Drive / URL) or
/// a crisp built-in pop illustration for bundled starter letters.
class LetterIllustrationView extends StatelessWidget {
  const LetterIllustrationView({
    super.key,
    required this.letter,
    required this.theme,
  });

  final Letter letter;
  final PopThemeSpec theme;

  @override
  Widget build(BuildContext context) {
    if (letter.imageUrl != null && letter.imageUrl!.trim().isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: theme.border, width: 2),
            borderRadius: BorderRadius.circular(18),
            color: Colors.white,
          ),
          child: Image.network(
            letter.imageUrl!,
            height: 170,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _FallbackBanner(
              icon: letter.stampIcon,
              label: '画像を読み込めませんでした',
              theme: theme,
            ),
          ),
        ),
      );
    }

    switch (letter.illustrationKey) {
      case 'nikuman':
        return _FrameBox(
          borderColor: theme.ink,
          bgColor: const Color(0xFFFFF3DE),
          child: CustomPaint(
            size: const Size(double.infinity, 148),
            painter: _NikumanPainter(),
          ),
        );
      case 'penguin':
        return Row(
          children: [
            Expanded(
              child: _FrameBox(
                borderColor: theme.ink,
                bgColor: const Color(0xFFE8F8FF),
                child: Column(
                  children: [
                    _ComicLabel(text: 'あさ：やる気0%', ink: theme.ink),
                    const SizedBox(height: 6),
                    const Text('🐧💤', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 4),
                    Text(
                      'よこになって様子見',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.subInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FrameBox(
                borderColor: theme.ink,
                bgColor: const Color(0xFFFFF5CC),
                child: Column(
                  children: [
                    _ComicLabel(text: 'ひる：3割ですべる', ink: theme.ink),
                    const SizedBox(height: 6),
                    const Text('💨🐧', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 4),
                    Text(
                      'スーーッ',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: theme.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      case 'vending':
        return _FrameBox(
          borderColor: theme.ink,
          bgColor: const Color(0xFF232946),
          child: CustomPaint(
            size: const Size(double.infinity, 148),
            painter: _VendingPainter(),
          ),
        );
      default:
        return _FallbackBanner(
          icon: letter.stampIcon,
          label: letter.subtitle,
          theme: theme,
        );
    }
  }
}

class _ComicLabel extends StatelessWidget {
  const _ComicLabel({required this.text, required this.ink});

  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: ink, width: 1.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
      ),
    );
  }
}

class _FrameBox extends StatelessWidget {
  const _FrameBox({
    required this.borderColor,
    required this.bgColor,
    required this.child,
  });

  final Color borderColor;
  final Color bgColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 2.2),
      ),
      child: child,
    );
  }
}

class _FallbackBanner extends StatelessWidget {
  const _FallbackBanner({
    required this.icon,
    required this.label,
    required this.theme,
  });

  final String icon;
  final String label;
  final PopThemeSpec theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.secondary.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.border, width: 2),
      ),
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 38)),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: theme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _NikumanPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const inkColor = Color(0xFF2D2638);
    final stroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // Warm sun circle
    canvas.drawCircle(
      Offset(size.width - 36, 26),
      20,
      Paint()..color = const Color(0xFFFFD95A).withValues(alpha: 0.7),
    );

    // Steam waves
    final steam = Paint()
      ..color = const Color(0xFFFF85A1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    for (final dx in [-36.0, 0.0, 36.0]) {
      final path = Path()
        ..moveTo(cx + dx, 36)
        ..quadraticBezierTo(cx + dx - 8, 22, cx + dx + 3, 10);
      canvas.drawPath(path, steam);
    }

    // Plate shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, 126), width: 146, height: 20),
      Paint()..color = const Color(0xFFE8C9A0),
    );

    // Steamed bun body
    final bunPath = Path()
      ..moveTo(cx - 64, 114)
      ..cubicTo(cx - 64, 64, cx - 32, 48, cx, 48)
      ..cubicTo(cx + 32, 48, cx + 64, 64, cx + 64, 114)
      ..cubicTo(cx + 64, 124, cx + 50, 126, cx, 126)
      ..cubicTo(cx - 50, 126, cx - 64, 124, cx - 64, 114)
      ..close();
    canvas.drawPath(bunPath, Paint()..color = Colors.white);
    canvas.drawPath(bunPath, stroke);

    // Top crease
    canvas.drawPath(
      Path()
        ..moveTo(cx - 12, 56)
        ..quadraticBezierTo(cx, 66, cx + 12, 56),
      stroke..strokeWidth = 2.4,
    );
    canvas.drawLine(Offset(cx, 48), Offset(cx, 63), stroke);

    // Face
    canvas.drawCircle(Offset(cx - 20, 94), 3.8, Paint()..color = inkColor);
    canvas.drawCircle(Offset(cx + 20, 94), 3.8, Paint()..color = inkColor);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 30, 101), width: 12, height: 7),
      Paint()..color = const Color(0xFFFFB3C6),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 30, 101), width: 12, height: 7),
      Paint()..color = const Color(0xFFFFB3C6),
    );
    canvas.drawPath(
      Path()
        ..moveTo(cx - 8, 99)
        ..quadraticBezierTo(cx, 107, cx + 8, 99),
      stroke..strokeWidth = 2.8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VendingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;

    // Crescent moon
    canvas.drawCircle(const Offset(36, 28), 13, Paint()..color = const Color(0xFFFFE57F));
    canvas.drawCircle(const Offset(42, 24), 11, Paint()..color = const Color(0xFF232946));

    // Stars
    final starPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(size.width - 36, 22), 2.5, starPaint);
    canvas.drawCircle(Offset(size.width - 20, 42), 2.0, Paint()..color = const Color(0xFFFFE57F));
    canvas.drawCircle(const Offset(76, 20), 2.0, starPaint);

    // Machine body
    final machineRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 76), width: 92, height: 118),
      const Radius.circular(12),
    );
    canvas.drawRRect(machineRect, Paint()..color = const Color(0xFFE4F0FF));
    canvas.drawRRect(
      machineRect,
      Paint()
        ..color = const Color(0xFF121629)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Display window
    final windowRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, 52), width: 72, height: 50),
      const Radius.circular(6),
    );
    canvas.drawRRect(windowRect, Paint()..color = Colors.white);

    // Drinks
    final colors = [
      const Color(0xFFFF85A1),
      const Color(0xFF4CC9B0),
      const Color(0xFFFFD95A),
      const Color(0xFFA78BFA),
      const Color(0xFF60A5FA),
    ];
    for (int i = 0; i < 5; i++) {
      final row = i ~/ 3;
      final col = i % 3;
      final x = cx - 28 + col * 21;
      final y = 33.0 + row * 22;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 14, 15),
          const Radius.circular(3),
        ),
        Paint()..color = colors[i],
      );
    }

    // Glowing bottom-right mystery button
    final glowBtn = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx + 12, 53, 18, 18),
      const Radius.circular(4),
    );
    canvas.drawRRect(glowBtn, Paint()..color = const Color(0xFFFFE57F));
    canvas.drawRRect(
      glowBtn,
      Paint()
        ..color = const Color(0xFFFF6B57)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Pickup slot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, 108), width: 66, height: 24),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFF232946),
    );
    canvas.drawCircle(
      Offset(cx, 108),
      8,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
