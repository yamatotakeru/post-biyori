import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'mini_game_web_bridge.dart';

int _nextIframeId = 0;

/// Web implementation of [MiniGameView] using a strictly sandboxed `<iframe srcdoc>`.
///
/// Uses `sandbox="allow-scripts"` WITHOUT `allow-same-origin` so the mini-game runs
/// in an opaque origin and cannot access the parent app's DOM or storage.
/// Forwards Space / WASD / Arrow keyboard events from the host browser window into
/// the iframe via `postMessage` so games respond immediately without needing focus.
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
  static const _forwardedCodes = <String>{
    'Space',
    'KeyW',
    'KeyA',
    'KeyS',
    'KeyD',
    'ArrowUp',
    'ArrowLeft',
    'ArrowDown',
    'ArrowRight',
  };

  late final String _viewType;
  web.HTMLIFrameElement? _iframe;
  late final JSFunction _onKeyDown;
  late final JSFunction _onKeyUp;

  @override
  void initState() {
    super.initState();
    _viewType = 'post-biyori-minigame-${_nextIframeId++}';
    final bridgedHtml = injectWebKeyboardBridge(widget.htmlContent);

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
      iframe.setAttribute('srcdoc', bridgedHtml);
      _iframe = iframe;
      return iframe;
    });

    _onKeyDown = ((web.KeyboardEvent event) {
      _forwardKeyEvent('keydown', event);
    }).toJS;
    _onKeyUp = ((web.KeyboardEvent event) {
      _forwardKeyEvent('keyup', event);
    }).toJS;

    web.window.addEventListener('keydown', _onKeyDown);
    web.window.addEventListener('keyup', _onKeyUp);
  }

  void _forwardKeyEvent(String type, web.KeyboardEvent event) {
    final code = event.code;
    final key = event.key;
    if (!_forwardedCodes.contains(code) && key != ' ') {
      return;
    }

    // Do not hijack typing if an input/textarea ever has focus in the host page.
    final activeTag = web.document.activeElement?.tagName.toUpperCase();
    if (activeTag == 'INPUT' || activeTag == 'TEXTAREA') {
      return;
    }

    final targetWindow = _iframe?.contentWindow;
    if (targetWindow == null) return;

    event.preventDefault();
    final payload = <String, Object>{
      'source': 'post-biyori-kbd',
      'type': type,
      'code': code,
      'key': key,
      'repeat': event.repeat,
    }.jsify();
    targetWindow.postMessage(payload, '*'.toJS);
  }

  @override
  void dispose() {
    web.window.removeEventListener('keydown', _onKeyDown);
    web.window.removeEventListener('keyup', _onKeyUp);
    _iframe = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(viewType: _viewType);
  }
}
