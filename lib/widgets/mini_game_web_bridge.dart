/// Injects a lightweight Web-only keyboard bridge into mini-game HTML so desktop
/// browser players can play with:
///   - `Space`      : click / tap equivalent (button click, pointerdown/up, long-press jump)
///   - `W / A / S / D` : Up / Left / Down / Right (Arrow key events + smooth virtual pointer/drag)
///
/// Works with both existing pointer-driven games (shooter, endless runner, letter catch)
/// and future keyboard-driven games without modifying Drive-hosted HTML packages.
String injectWebKeyboardBridge(String htmlContent) {
  const marker = 'data-post-biyori-kbd-bridge';
  if (htmlContent.contains(marker)) {
    return htmlContent;
  }

  const bridgeScript = r'''
<script data-post-biyori-kbd-bridge="1">
(function () {
  if (window.__pbKbdBridgeInstalled) return;
  window.__pbKbdBridgeInstalled = true;

  var WASD_TO_ARROW = {
    KeyW: 'ArrowUp',
    KeyA: 'ArrowLeft',
    KeyS: 'ArrowDown',
    KeyD: 'ArrowRight'
  };
  var DIR_KEYS = {
    KeyW: 'up', ArrowUp: 'up',
    KeyA: 'left', ArrowLeft: 'left',
    KeyS: 'down', ArrowDown: 'down',
    KeyD: 'right', ArrowRight: 'right'
  };

  var held = { up: false, left: false, down: false, right: false };
  var spaceDown = false;
  var usingKeyboard = false;
  var draggingCanvas = null;
  var vx = 0;
  var vy = 0;
  var posInitialized = false;
  var cursorEl = null;
  var rafId = null;
  var lastTs = 0;

  function ensureInitPos() {
    var w = window.innerWidth || 360;
    var h = window.innerHeight || 600;
    if (!posInitialized) {
      vx = w * 0.5;
      vy = h * 0.68;
      posInitialized = true;
    } else {
      vx = Math.max(12, Math.min(w - 12, vx));
      vy = Math.max(12, Math.min(h - 12, vy));
    }
  }

  function ensureCursor() {
    if (cursorEl || !document.body) return cursorEl;
    var el = document.createElement('div');
    el.setAttribute('aria-hidden', 'true');
    el.style.cssText = [
      'position:fixed',
      'width:22px',
      'height:22px',
      'margin-left:-11px',
      'margin-top:-11px',
      'border-radius:50%',
      'border:2.5px solid #2D2638',
      'background:rgba(255,217,90,0.72)',
      'box-shadow:0 0 0 2px rgba(255,255,255,0.85)',
      'pointer-events:none',
      'z-index:2147483647',
      'display:none',
      'transition:transform 0.06s ease'
    ].join(';');
    document.body.appendChild(el);
    cursorEl = el;
    return cursorEl;
  }

  function updateCursorVisual(activeClick) {
    var el = ensureCursor();
    if (!el) return;
    if (!usingKeyboard) {
      el.style.display = 'none';
      return;
    }
    el.style.display = 'block';
    el.style.left = Math.round(vx) + 'px';
    el.style.top = Math.round(vy) + 'px';
    el.style.transform = activeClick ? 'scale(1.35)' : 'scale(1)';
  }

  function isVisible(el) {
    if (!el || !el.isConnected) return false;
    var st = window.getComputedStyle(el);
    if (st.display === 'none' || st.visibility === 'hidden' || Number(st.opacity) === 0) {
      return false;
    }
    var r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0;
  }

  function findVisibleOverlayButton() {
    var overlays = document.querySelectorAll('.overlay, [role="dialog"]');
    for (var i = 0; i < overlays.length; i++) {
      if (!isVisible(overlays[i])) continue;
      var btn = overlays[i].querySelector('button, .btn, [role="button"]');
      if (btn && isVisible(btn)) return btn;
    }
    return null;
  }

  function findTargetAtCursor() {
    ensureInitPos();
    var direct = document.elementFromPoint(vx, vy);
    // Slightly forgiving hit radius for moving clickable items (e.g. falling letters)
    if (!direct || direct === document.body || direct === document.documentElement || direct.classList.contains('stage')) {
      var items = document.querySelectorAll('.item, button, .btn');
      var best = null;
      var bestDist = 36;
      for (var i = 0; i < items.length; i++) {
        if (!isVisible(items[i])) continue;
        var r = items[i].getBoundingClientRect();
        var cx = r.left + r.width / 2;
        var cy = r.top + r.height / 2;
        var d = Math.hypot(cx - vx, cy - vy);
        if (d < bestDist) {
          bestDist = d;
          best = items[i];
        }
      }
      if (best) return best;
    }
    return direct || document.querySelector('canvas') || document.body;
  }

  function makePointerEvent(type, x, y, buttons) {
    var init = {
      bubbles: true,
      cancelable: true,
      composed: true,
      clientX: x,
      clientY: y,
      pointerId: 99,
      pointerType: 'mouse',
      isPrimary: true,
      button: 0,
      buttons: buttons
    };
    try {
      return new PointerEvent(type, init);
    } catch (_) {
      return new MouseEvent(type.replace('pointer', 'mouse'), init);
    }
  }

  function dispatchSyntheticArrow(type, arrowKey) {
    try {
      var ev = new KeyboardEvent(type, {
        key: arrowKey,
        code: arrowKey,
        bubbles: true,
        cancelable: true
      });
      window.dispatchEvent(ev);
      document.dispatchEvent(ev);
    } catch (_) {}
  }

  function anyDirHeld() {
    return held.up || held.left || held.down || held.right;
  }

  function stepMove(ts) {
    if (!anyDirHeld()) {
      rafId = null;
      lastTs = 0;
      return;
    }
    var dt = lastTs ? Math.min(0.05, (ts - lastTs) / 1000) : 0.016;
    lastTs = ts;
    ensureInitPos();

    var dx = (held.right ? 1 : 0) - (held.left ? 1 : 0);
    var dy = (held.down ? 1 : 0) - (held.up ? 1 : 0);
    if (dx !== 0 && dy !== 0) {
      dx *= 0.7071;
      dy *= 0.7071;
    }

    var speed = 340; // px/sec — snappy for shooters and cursor aiming
    var w = window.innerWidth || 360;
    var h = window.innerHeight || 600;
    vx = Math.max(12, Math.min(w - 12, vx + dx * speed * dt));
    vy = Math.max(12, Math.min(h - 12, vy + dy * speed * dt));

    updateCursorVisual(spaceDown);

    // If a full-viewport canvas is active (no overlay blocking), drive pointer drag smoothly
    var overlayBtn = findVisibleOverlayButton();
    var canvas = document.querySelector('canvas');
    if (!overlayBtn && canvas && isVisible(canvas)) {
      if (draggingCanvas !== canvas) {
        draggingCanvas = canvas;
        canvas.dispatchEvent(makePointerEvent('pointerdown', vx, vy, 1));
      }
      canvas.dispatchEvent(makePointerEvent('pointermove', vx, vy, 1));
    }

    rafId = requestAnimationFrame(stepMove);
  }

  function stopCanvasDrag() {
    if (draggingCanvas) {
      try {
        window.dispatchEvent(makePointerEvent('pointerup', vx, vy, 0));
      } catch (_) {}
      draggingCanvas = null;
    }
  }

  function handleSpaceDown() {
    if (spaceDown) return;
    spaceDown = true;
    ensureInitPos();

    var overlayBtn = findVisibleOverlayButton();
    if (overlayBtn) {
      overlayBtn.click();
      return;
    }

    updateCursorVisual(true);
    var target = findTargetAtCursor();
    if (!target) return;

    var r = target.getBoundingClientRect ? target.getBoundingClientRect() : null;
    var cx = (target.tagName === 'BUTTON' || target.classList.contains('btn') || target.classList.contains('item')) && r
      ? r.left + r.width / 2
      : vx;
    var cy = (target.tagName === 'BUTTON' || target.classList.contains('btn') || target.classList.contains('item')) && r
      ? r.top + r.height / 2
      : vy;

    target.dispatchEvent(makePointerEvent('pointerdown', cx, cy, 1));
    if (typeof target.click === 'function' && target !== document.body && target.tagName !== 'CANVAS') {
      target.click();
    }
  }

  function handleSpaceUp() {
    if (!spaceDown) return;
    spaceDown = false;
    updateCursorVisual(false);

    var target = findTargetAtCursor();
    if (target) {
      target.dispatchEvent(makePointerEvent('pointerup', vx, vy, 0));
    }
    window.dispatchEvent(makePointerEvent('pointerup', vx, vy, 0));
    // Allow ongoing WASD drag to re-engage cleanly on the next animation frame
    draggingCanvas = null;
  }

  function normalizeCode(code, key) {
    if (code) return code;
    if (key === ' ') return 'Space';
    if (key === 'w' || key === 'W') return 'KeyW';
    if (key === 'a' || key === 'A') return 'KeyA';
    if (key === 's' || key === 'S') return 'KeyS';
    if (key === 'd' || key === 'D') return 'KeyD';
    return key || '';
  }

  function handleBridgeKey(type, rawCode, rawKey, repeat) {
    var code = normalizeCode(rawCode, rawKey);

    if (code === 'Space' || rawKey === ' ') {
      if (type === 'keydown') {
        if (!repeat) handleSpaceDown();
      } else if (type === 'keyup') {
        handleSpaceUp();
      }
      return true;
    }

    var dir = DIR_KEYS[code];
    if (dir) {
      if (type === 'keydown') {
        usingKeyboard = true;
        ensureInitPos();
        if (!held[dir]) {
          held[dir] = true;
          updateCursorVisual(spaceDown);
          if (!rafId) rafId = requestAnimationFrame(stepMove);
        }
        if (WASD_TO_ARROW[code]) {
          dispatchSyntheticArrow('keydown', WASD_TO_ARROW[code]);
        }
      } else if (type === 'keyup') {
        held[dir] = false;
        if (!anyDirHeld()) {
          stopCanvasDrag();
        }
        if (WASD_TO_ARROW[code]) {
          dispatchSyntheticArrow('keyup', WASD_TO_ARROW[code]);
        }
      }
      return true;
    }
    return false;
  }

  // Receive keys forwarded from the Flutter Web host window (works even before clicking the iframe)
  window.addEventListener('message', function (ev) {
    var d = ev.data;
    if (!d || d.source !== 'post-biyori-kbd') return;
    handleBridgeKey(d.type, d.code, d.key, !!d.repeat);
  });

  // Also handle keys directly when the iframe itself has focus (ignore synthetic events)
  window.addEventListener('keydown', function (e) {
    if (!e.isTrusted) return;
    if (handleBridgeKey('keydown', e.code, e.key, e.repeat)) {
      e.preventDefault();
    }
  }, true);

  window.addEventListener('keyup', function (e) {
    if (!e.isTrusted) return;
    if (handleBridgeKey('keyup', e.code, e.key, false)) {
      e.preventDefault();
    }
  }, true);

  // Sync virtual pointer when user uses real mouse/touch, and hide virtual reticle
  window.addEventListener('pointermove', function (e) {
    if (!e.isTrusted) return;
    vx = e.clientX;
    vy = e.clientY;
    posInitialized = true;
    if (usingKeyboard) {
      usingKeyboard = false;
      updateCursorVisual(false);
    }
  }, true);

  window.addEventListener('blur', function () {
    held.up = held.left = held.down = held.right = false;
    spaceDown = false;
    stopCanvasDrag();
  });
})();
</script>
''';

  final bodyCloseIdx = htmlContent.toLowerCase().lastIndexOf('</body>');
  if (bodyCloseIdx != -1) {
    return htmlContent.substring(0, bodyCloseIdx) +
        bridgeScript +
        htmlContent.substring(bodyCloseIdx);
  }
  return '$htmlContent\n$bridgeScript';
}
