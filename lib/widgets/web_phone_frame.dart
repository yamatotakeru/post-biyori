import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/pop_theme.dart';

/// Wraps the application in a sleek smartphone mockup frame ONLY when running
/// on a wide web browser viewport (desktop/tablet).
///
/// On Android/iOS native apps and narrow mobile browsers (`width <= 520px`),
/// this renders [child] full-bleed with zero overhead.
class WebPhoneFrame extends StatelessWidget {
  const WebPhoneFrame({
    super.key,
    required this.theme,
    required this.child,
    this.forceShowForTest = false,
  });

  final PopThemeSpec theme;
  final Widget child;
  final bool forceShowForTest;

  static const double _desktopBreakpoint = 520.0;
  static const double _idealScreenWidth = 396.0;
  static const double _idealScreenHeight = 812.0;

  static bool shouldShowFrame(BoxConstraints constraints, {bool force = false}) {
    return (kIsWeb || force) && constraints.maxWidth > _desktopBreakpoint;
  }

  /// Ensures [MediaQuery.size] inside [MaterialApp] matches the framed viewport
  /// rather than the outer desktop browser window.
  static Widget constrainMediaQuery(BuildContext context, Widget? child) {
    if (child == null) return const SizedBox.shrink();
    if (!kIsWeb) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        final mq = MediaQuery.of(context);
        if ((mq.size.width - constraints.maxWidth).abs() < 1 &&
            (mq.size.height - constraints.maxHeight).abs() < 1) {
          return child;
        }
        return MediaQuery(
          data: mq.copyWith(
            size: Size(constraints.maxWidth, constraints.maxHeight),
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && !forceShowForTest) {
      return child;
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (!shouldShowFrame(constraints, force: forceShowForTest)) {
            return child;
          }

          final availW = constraints.maxWidth;
          final availH = constraints.maxHeight;

          // Compute responsive phone screen dimensions that always fit cleanly
          // inside the desktop viewport without clipping or scrolling.
          const bezelPaddingH = 26.0; // left + right bezel
          const bezelPaddingV = 44.0; // top + bottom bezel + notch chrome
          const outerMargin = 28.0;

          final maxScreenH =
              (availH - outerMargin * 2 - bezelPaddingV).clamp(500.0, _idealScreenHeight);
          final aspect = _idealScreenWidth / _idealScreenHeight;
          final maxScreenW = (availW - outerMargin * 2 - bezelPaddingH)
              .clamp(320.0, _idealScreenWidth);

          double screenH = maxScreenH;
          double screenW = screenH * aspect;
          if (screenW > maxScreenW) {
            screenW = maxScreenW;
            screenH = screenW / aspect;
          }

          final showSideCaption = availW >= screenW + 340;

          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.bgTop,
                  theme.bgMid,
                  theme.bgBottom,
                ],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Subtle decorative background circles matching the active theme
                Positioned(
                  top: -90,
                  left: -70,
                  child: Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.secondary.withValues(alpha: 0.25),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -110,
                  right: -80,
                  child: Container(
                    width: 340,
                    height: 340,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.accent.withValues(alpha: 0.20),
                    ),
                  ),
                ),

                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (showSideCaption) ...[
                        _DesktopSideInfo(theme: theme),
                        const SizedBox(width: 44),
                      ],
                      // Smartphone Bezel
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF231F2E),
                          borderRadius: BorderRadius.circular(44),
                          border: Border.all(
                            color: const Color(0xFF423B54),
                            width: 3,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: theme.ink.withValues(alpha: 0.28),
                              blurRadius: 36,
                              offset: const Offset(0, 18),
                            ),
                            BoxShadow(
                              color: theme.ink.withValues(alpha: 0.14),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Top speaker pill / camera dot
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 54,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3E384E),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF3A4E68),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Inner Phone Viewport
                            ClipRRect(
                              borderRadius: BorderRadius.circular(30),
                              child: SizedBox(
                                width: screenW,
                                height: screenH,
                                child: child,
                              ),
                            ),
                            const SizedBox(height: 10),
                            // Bottom home indicator bar
                            Container(
                              width: 108,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.32),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DesktopSideInfo extends StatelessWidget {
  const _DesktopSideInfo({required this.theme});

  final PopThemeSpec theme;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 248,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: theme.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.border, width: 2.5),
              boxShadow: theme.cardShadow,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15.5),
              child: Image.asset(
                'assets/branding/app_icon_512.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'ポスト日和',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: theme.ink,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'ネタで一時の安らぎを —\nポストに届く小さなひとやすみ便',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: theme.subInk,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.cardBg.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: theme.border, width: 2),
              boxShadow: theme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '💡 ブラウザ版のあそびかた',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: theme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '・マウスクリック／ドラッグでそのまま操作できます\n・ミニゲーム中は WASD（移動）＋ Space（クリック）でも遊べます\n・スマホのブラウザから開くと自動で全画面表示になります\n・広告なし・完全無料で楽しめます',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.6,
                    color: theme.subInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
