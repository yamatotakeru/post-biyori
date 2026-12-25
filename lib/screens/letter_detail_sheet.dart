import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../models/letter.dart';
import '../theme/pop_theme.dart';
import '../widgets/letter_illustrations.dart';
import '../widgets/mini_game_view.dart';
import 'fullscreen_game_screen.dart';

class LetterDetailSheet extends StatefulWidget {
  const LetterDetailSheet({
    super.key,
    required this.letter,
    required this.theme,
    required this.isFavorite,
    required this.onToggleFavorite,
  });

  final Letter letter;
  final PopThemeSpec theme;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  @override
  State<LetterDetailSheet> createState() => _LetterDetailSheetState();
}

class _LetterDetailSheetState extends State<LetterDetailSheet> {
  late bool _isFavorite;
  late final ConfettiController _confetti;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
    _confetti = ConfettiController(duration: const Duration(milliseconds: 900));
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _confetti.dispose();
    super.dispose();
  }

  void _handleFavoriteTap() {
    setState(() {
      _isFavorite = !_isFavorite;
    });
    if (_isFavorite) {
      _confetti.play();
    }
    widget.onToggleFavorite();
  }

  Future<void> _openFullscreenGame() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => FullscreenGameScreen(
          letter: widget.letter,
          theme: widget.theme,
          isFavorite: _isFavorite,
          onToggleFavorite: _handleFavoriteTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final letter = widget.letter;
    final theme = widget.theme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            constraints: const BoxConstraints(maxHeight: 640, maxWidth: 420),
            decoration: BoxDecoration(
              color: letter.paperColor,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: theme.border, width: theme.borderWidth),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Envelope Strip
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: letter.envelopeColor,
                    border: Border(
                      bottom: BorderSide(color: theme.border, width: 2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.border, width: 1.8),
                        ),
                        child: Text(
                          letter.stampIcon,
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${letter.genre}便 ・ ${letter.displayDate}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: theme.ink,
                              ),
                            ),
                            Text(
                              letter.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.ink.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: theme.border, width: 2),
                          ),
                          child: Icon(Icons.close, size: 18, color: theme.ink),
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Paper Body
                Flexible(
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: kIsWeb,
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(18),
                      child: Stack(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 92),
                                child: Text(
                                  letter.title,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    height: 1.35,
                                    color: theme.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Content by Letter Type
                              if (letter.type == LetterType.interactive &&
                                  letter.htmlContent != null) ...[
                                if (letter.isFullscreenGame)
                                  _buildFullscreenLaunchCard(letter, theme)
                                else ...[
                                  SizedBox(
                                    width: double.infinity,
                                    child: GestureDetector(
                                      onTap: _openFullscreenGame,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 14,
                                        ),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: theme.secondary,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: theme.border,
                                            width: 2,
                                          ),
                                        ),
                                        child: Text(
                                          '⛶ 全画面で大きくあそぶ',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: theme.ink,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  MiniGameView(
                                    htmlContent: letter.htmlContent!,
                                    theme: theme,
                                    height: letter.gameHeight,
                                  ),
                                ],
                              ]
                            else ...[
                              LetterIllustrationView(
                                letter: letter,
                                theme: theme,
                              ),
                              const SizedBox(height: 14),
                              if (letter.caption != null &&
                                  letter.caption!.isNotEmpty) ...[
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: theme.border,
                                      width: 2,
                                    ),
                                  ),
                                  child: Text(
                                    letter.caption!,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      height: 1.6,
                                      color: theme.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              for (final paragraph in letter.body) ...[
                                Text(
                                  paragraph,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.75,
                                    color: theme.ink,
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                            ],

                            if (letter.ps != null && letter.ps!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: letter.envelopeColor
                                      .withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: theme.border.withValues(alpha: 0.6),
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  letter.ps!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: theme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),

                        // Animated Favorite Stamp
                        if (_isFavorite)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Transform.rotate(
                              angle: -0.16,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE57F),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFFD9356E),
                                    width: 2.2,
                                  ),
                                ),
                                child: const Text(
                                  '★ とっておき済',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFFD9356E),
                                  ),
                                ),
                              )
                                  .animate()
                                  .scale(
                                    begin: const Offset(1.8, 1.8),
                                    end: const Offset(1, 1),
                                    duration: 320.ms,
                                    curve: Curves.elasticOut,
                                  )
                                  .fadeIn(duration: 180.ms),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Footer Action Bar
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: theme.border, width: 2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _handleFavoriteTap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 12,
                            ),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color:
                                  _isFavorite ? theme.secondary : theme.cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: theme.border, width: 2),
                              boxShadow: theme.cardShadow,
                            ),
                            child: Text(
                              _isFavorite
                                  ? '⭐ たからばこ保存ずみ'
                                  : '☆ とっておく（端末保存）',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: theme.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 18,
                          ),
                          decoration: BoxDecoration(
                            color: theme.primary,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: theme.border, width: 2),
                          ),
                          child: Text(
                            'とじる',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: theme.primaryText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                begin: 0.08,
                end: 0,
                duration: 280.ms,
                curve: Curves.easeOutCubic,
              )
              .fadeIn(duration: 220.ms),

          // Confetti Cannon Overlay
          IgnorePointer(
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirection: math.pi / 2,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 24,
              colors: const [
                Color(0xFFFF6B57),
                Color(0xFFFFD95A),
                Color(0xFF4CC9B0),
                Color(0xFF5C9BFF),
                Color(0xFFFF85A1),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFullscreenLaunchCard(Letter letter, PopThemeSpec theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.border, width: 2.2),
        boxShadow: theme.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: letter.envelopeColor,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: theme.border, width: 2),
            ),
            child: Text(letter.stampIcon, style: const TextStyle(fontSize: 34)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: theme.secondary,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: theme.border, width: 1.5),
            ),
            child: Text(
              '🎮 全画面ミニゲーム',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: theme.ink,
              ),
            ),
          ),
          if (letter.body.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final line in letter.body) ...[
              Text(
                line,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: theme.ink,
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: GestureDetector(
              onTap: _openFullscreenGame,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.primary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: theme.border, width: 2.2),
                  boxShadow: theme.buttonShadow,
                ),
                child: Text(
                  '▶ 全画面でゲームをひらく！',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    color: theme.primaryText,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
