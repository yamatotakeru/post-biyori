import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme/pop_theme.dart';
import 'mini_game_web_stub.dart'
    if (dart.library.js_interop) 'mini_game_web_impl.dart' as web_game;

/// Sandboxed offline HTML mini-game player using [WebViewWidget].
/// Uses a virtual local origin so Web APIs (such as localStorage) work cleanly
/// on Android WebView, while blocking external navigation and exposing no native JS bridges.
class MiniGameView extends StatefulWidget {
  const MiniGameView({
    super.key,
    required this.htmlContent,
    required this.theme,
    this.height = 320,
    this.expandToFill = false,
  });

  final String htmlContent;
  final PopThemeSpec theme;
  final double height;
  final bool expandToFill;

  @override
  State<MiniGameView> createState() => _MiniGameViewState();
}

class _MiniGameViewState extends State<MiniGameView> {
  static const _sandboxBaseUrl = 'https://postbiyori.local/';

  WebViewController? _controller;
  bool _supported = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    // On Web, build() renders a strictly sandboxed <iframe srcdoc>.
    if (kIsWeb) {
      _supported = true;
      return;
    }

    // Gracefully skip platform WebView creation in headless unit/widget tests.
    if (WebViewPlatform.instance == null) {
      _supported = false;
      return;
    }

    try {
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF14182B))
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              // Strictly sandbox: disallow leaving the local inline game page.
              if (request.url.startsWith('about:') ||
                  request.url.startsWith('data:') ||
                  request.url.startsWith(_sandboxBaseUrl)) {
                return NavigationDecision.navigate;
              }
              return NavigationDecision.prevent;
            },
          ),
        )
        ..loadHtmlString(
          widget.htmlContent,
          baseUrl: _sandboxBaseUrl,
        );

      _controller = controller;
      _supported = true;
    } catch (_) {
      _supported = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget? webIframe =
        kIsWeb ? web_game.buildWebMiniGameView(widget.htmlContent) : null;

    final child = webIframe ??
        (_supported && _controller != null
            ? WebViewWidget(
                controller: _controller!,
                gestureRecognizers:
                    const <Factory<OneSequenceGestureRecognizer>>{
                  Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
                },
              )
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🎮', style: TextStyle(fontSize: 36)),
                      const SizedBox(height: 8),
                      Text(
                        'HTMLミニゲーム（サンドボックス実行）',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: widget.theme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Android / iOS / Web ブラウザ上でそのまま遊べます',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.theme.subInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ));

    if (widget.expandToFill) {
      return SizedBox.expand(child: child);
    }

    return Container(
      height: widget.height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: widget.theme.border, width: 2.2),
      ),
      child: child,
    );
  }
}
