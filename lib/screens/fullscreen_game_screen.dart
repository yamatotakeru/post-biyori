import 'package:material_ui/material_ui.dart';

import '../models/letter.dart';
import '../theme/pop_theme.dart';
import '../widgets/mini_game_view.dart';

/// Fullscreen portrait modal view for immersive mini-games.
/// Gives nearly the entire device viewport to the sandboxed HTML5 WebView
/// without requiring the user to rotate their phone.
class FullscreenGameScreen extends StatefulWidget {
  const FullscreenGameScreen({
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
  State<FullscreenGameScreen> createState() => _FullscreenGameScreenState();
}

class _FullscreenGameScreenState extends State<FullscreenGameScreen> {
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
  }

  void _handleFav() {
    setState(() => _isFavorite = !_isFavorite);
    widget.onToggleFavorite();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final letter = widget.letter;

    return Scaffold(
      backgroundColor: t.ink,
      body: SafeArea(
        child: Column(
          children: [
            // Compact Top Control Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: letter.envelopeColor,
                border: Border(
                  bottom: BorderSide(color: t.border, width: 2),
                ),
              ),
              child: Row(
                children: [
                  Text(letter.stampIcon, style: const TextStyle(fontSize: 18)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      letter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: t.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _handleFav,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _isFavorite ? t.secondary : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: t.border, width: 1.8),
                      ),
                      child: Text(
                        _isFavorite ? '⭐ 保存済' : '☆ 保存',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: t.border, width: 1.8),
                      ),
                      child: Text(
                        '✕ おわる',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: t.primaryText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Fullscreen Sandboxed Game Viewport
            Expanded(
              child: MiniGameView(
                htmlContent: letter.htmlContent ?? '',
                theme: t,
                expandToFill: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
