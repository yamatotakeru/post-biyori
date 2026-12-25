import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

int _nextIframeId = 0;

/// Web implementation of [MiniGameView] using a strictly sandboxed `<iframe srcdoc>`.
///
/// Uses `sandbox="allow-scripts"` WITHOUT `allow-same-origin` so the mini-game runs
/// in an opaque origin and cannot access the parent app's DOM or storage.
Widget? buildWebMiniGameView(String htmlContent) {
  return _WebSandboxedIframe(htmlContent: htmlContent);
}

class _WebSandboxedIframe extends StatefulWidget {
  const _WebSandboxedIframe({required this.htmlContent});

  final String htmlContent;

  @override
  State<_WebSandboxedIframe> createState() => _WebSandboxedIframeState();
}

class _WebSandboxedIframeState extends State<_WebSandboxedIframe> {
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'post-biyori-minigame-${_nextIframeId++}';
    final html = widget.htmlContent;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final iframe = web.HTMLIFrameElement()
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..style.backgroundColor = '#14182B';
      iframe.setAttribute('sandbox', 'allow-scripts');
      iframe.setAttribute('allow', 'autoplay');
      iframe.setAttribute('scrolling', 'auto');
      iframe.setAttribute('srcdoc', html);
      return iframe;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
