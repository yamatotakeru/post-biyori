import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../models/letter.dart';
import '../theme/pop_theme.dart';

/// Animated pop mailbox widget with drifting clouds, layered hills,
/// springing red flag, and a peeking wiggling envelope when unread mail exists.
class MailboxIllustration extends StatefulWidget {
  const MailboxIllustration({
    super.key,
    required this.theme,
    required this.hasUnread,
    required this.letter,
  });

  final PopThemeSpec theme;
  final bool hasUnread;
  final Letter? letter;

  @override
  State<MailboxIllustration> createState() => _MailboxIllustrationState();
}

class _MailboxIllustrationState extends State<MailboxIllustration>
    with TickerProviderStateMixin {
  late final AnimationController _loopController;
  late final AnimationController _flagController;

  @override
  void initState() {
    super.initState();
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _flagController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
      value: widget.hasUnread ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant MailboxIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hasUnread != widget.hasUnread ||
        oldWidget.letter?.id != widget.letter?.id) {
      if (widget.hasUnread) {
        _flagController
          ..reset()
          ..forward();
      } else {
        _flagController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _loopController.dispose();
    _flagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_loopController, _flagController]),
      builder: (context, _) {
        final t = _loopController.value;
        final bobOffset = widget.hasUnread
            ? math.sin(t * math.pi * 2) * 5.0
            : 0.0;
        final wiggleRad = widget.hasUnread
            ? math.sin(t * math.pi * 4) * 0.055
            : 0.0;
        final cloudShift = math.sin(t * math.pi * 2) * 8.0;
        final flagProgress =
            Curves.elasticOut.transform(_flagController.value.clamp(0.0, 1.0));
        final pulse = t;

        return SizedBox(
          width: 250,
          height: 240,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.hasUnread)
                Transform.scale(
                  scale: 0.88 + pulse * 0.25,
                  child: Opacity(
                    opacity: (1.0 - pulse) * 0.4,
                    child: Container(
                      width: 170,
                      height: 170,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.theme.secondary,
                      ),
                    ),
                  ),
                ),
              CustomPaint(
                size: const Size(250, 240),
                painter: _MailboxPainter(
                  theme: widget.theme,
                  hasUnread: widget.hasUnread,
                  letter: widget.letter,
                  bobOffset: bobOffset,
                  wiggleRad: wiggleRad,
                  cloudShift: cloudShift,
                  flagProgress: flagProgress,
                ),
              ),
              if (widget.hasUnread && widget.letter != null)
                Positioned(
                  top: 76 + bobOffset,
                  right: 84,
                  child: Transform.rotate(
                    angle: wiggleRad,
                    child: Text(
                      widget.letter!.stampIcon,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              if (widget.hasUnread) ...[
                Positioned(
                  top: 68,
                  left: 26,
                  child: Transform.translate(
                    offset: Offset(0, -bobOffset * 0.6),
                    child: const Text('✨', style: TextStyle(fontSize: 18)),
                  ),
                ),
                Positioned(
                  top: 122,
                  right: 24,
                  child: Transform.translate(
                    offset: Offset(0, bobOffset * 0.6),
                    child: const Text('⭐', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _MailboxPainter extends CustomPainter {
  _MailboxPainter({
    required this.theme,
    required this.hasUnread,
    required this.letter,
    required this.bobOffset,
    required this.wiggleRad,
    required this.cloudShift,
    required this.flagProgress,
  });

  final PopThemeSpec theme;
  final bool hasUnread;
  final Letter? letter;
  final double bobOffset;
  final double wiggleRad;
  final double cloudShift;
  final double flagProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 260;
    final sy = size.height / 250;
    canvas.save();
    canvas.scale(sx, sy);

    final inkStroke = Paint()
      ..color = theme.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. Drifting Clouds
    final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.92);
    canvas.save();
    canvas.translate(cloudShift, 0);
    canvas.drawOval(Rect.fromCenter(center: const Offset(48, 40), width: 44, height: 22), cloudPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(62, 36), width: 32, height: 24), cloudPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(212, 52), width: 40, height: 20), cloudPaint);
    canvas.drawOval(Rect.fromCenter(center: const Offset(198, 48), width: 28, height: 20), cloudPaint);
    canvas.restore();

    // 2. Pastel Hills
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(130, 236), width: 244, height: 52),
      Paint()..color = theme.hill1,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(160, 242), width: 180, height: 40),
      Paint()..color = theme.hill2,
    );

    // 3. Mailbox Pole
    final poleRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(116, 160, 28, 72),
      const Radius.circular(8),
    );
    canvas.drawRRect(poleRect, Paint()..color = theme.postPole);
    canvas.drawRRect(poleRect, inkStroke);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(122, 165, 6, 60),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );

    // 4. Flag (rotates from lowered 78 deg to upright 0 deg)
    final flagAngle = (1.0 - flagProgress) * (78 * math.pi / 180);
    canvas.save();
    canvas.translate(184, 128);
    canvas.rotate(flagAngle);
    final flagStick = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4, -58, 9, 62),
      const Radius.circular(4.5),
    );
    canvas.drawRRect(flagStick, Paint()..color = const Color(0xFFFFD95A));
    canvas.drawRRect(flagStick, inkStroke..strokeWidth = 3.0);

    final flagHead = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, -58, 38, 28),
      const Radius.circular(6),
    );
    canvas.drawRRect(flagHead, Paint()..color = const Color(0xFFFF4F8B));
    canvas.drawRRect(flagHead, inkStroke..strokeWidth = 3.0);

    canvas.drawCircle(Offset.zero, 7, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, 7, inkStroke..strokeWidth = 3.0);
    canvas.restore();

    // 5. Mailbox Body (gently bobs when unread)
    canvas.save();
    canvas.translate(0, bobOffset);

    final bodyPath = Path()
      ..moveTo(68, 104)
      ..cubicTo(68, 68, 95, 56, 130, 56)
      ..cubicTo(165, 56, 192, 68, 192, 104)
      ..lineTo(192, 162)
      ..quadraticBezierTo(192, 172, 182, 172)
      ..lineTo(78, 172)
      ..quadraticBezierTo(68, 172, 68, 162)
      ..close();

    canvas.drawPath(bodyPath, Paint()..color = theme.postBody);
    canvas.drawPath(bodyPath, inkStroke..strokeWidth = 4.0);

    // Gloss highlight
    final glossPath = Path()
      ..moveTo(84, 94)
      ..cubicTo(86, 76, 100, 68, 118, 66);
    canvas.drawPath(
      glossPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );

    // Cute Face
    final dotPaint = Paint()..color = theme.ink;
    canvas.drawCircle(const Offset(106, 144), 3.6, dotPaint);
    canvas.drawCircle(const Offset(154, 144), 3.6, dotPaint);
    final smilePath = Path()
      ..moveTo(123, 148)
      ..quadraticBezierTo(130, 155, 137, 148);
    canvas.drawPath(smilePath, inkStroke..strokeWidth = 3.0);

    // Mail Slot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(86, 106, 88, 20),
        const Radius.circular(10),
      ),
      Paint()..color = theme.ink,
    );

    // 6. Peeking Envelope when unread
    if (hasUnread && letter != null) {
      canvas.save();
      canvas.translate(130, 108);
      canvas.rotate(wiggleRad);
      canvas.translate(-130, -108);

      final envRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(92, 74, 76, 46),
        const Radius.circular(8),
      );
      canvas.drawRRect(envRect, Paint()..color = letter!.envelopeColor);
      canvas.drawRRect(envRect, inkStroke..strokeWidth = 3.0);

      final flapPath = Path()
        ..moveTo(94, 77)
        ..lineTo(130, 103)
        ..lineTo(166, 77);
      canvas.drawPath(flapPath, Paint()..color = letter!.envelopeFlapColor);
      canvas.drawPath(flapPath, inkStroke..strokeWidth = 2.4);

      final stampRect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(144, 80, 17, 17),
        const Radius.circular(4),
      );
      canvas.drawRRect(stampRect, Paint()..color = letter!.stampColor);
      canvas.drawRRect(stampRect, inkStroke..strokeWidth = 1.6);

      canvas.restore();
    }

    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MailboxPainter oldDelegate) {
    return oldDelegate.theme.id != theme.id ||
        oldDelegate.hasUnread != hasUnread ||
        oldDelegate.letter?.id != letter?.id ||
        oldDelegate.bobOffset != bobOffset ||
        oldDelegate.wiggleRad != wiggleRad ||
        oldDelegate.cloudShift != cloudShift ||
        oldDelegate.flagProgress != flagProgress;
  }
}
