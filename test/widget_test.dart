import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:post_biyori/main.dart';
import 'package:post_biyori/services/letter_repository.dart';
import 'package:post_biyori/theme/pop_theme.dart';
import 'package:post_biyori/widgets/mini_game_web_bridge.dart';
import 'package:post_biyori/widgets/web_phone_frame.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpReady(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'Mailbox opens fullscreen game letter, launches fullscreen modal, and saves to favorites',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prefs = await SharedPreferences.getInstance();
    final repo = LetterRepository(prefs: prefs);
    await tester.pumpWidget(PostBiyoriApp(repository: repo));
    await _pumpReady(tester);

    // App title and initial unread letter CTA appear (newest: 2026-12-25)
    expect(find.text('ポスト日和'), findsOneWidget);
    expect(find.text('📬 ポストを開けて読む！'), findsOneWidget);

    // Open today's letter from the mailbox
    await tester.tap(find.text('📬 ポストを開けて読む！'));
    await _pumpReady(tester);

    // Fullscreen game launch card opens
    expect(find.text('てくてくラン — ながら横スクロール'), findsOneWidget);
    expect(find.text('▶ 全画面でゲームをひらく！'), findsOneWidget);

    // Launch fullscreen modal
    await tester.tap(find.text('▶ 全画面でゲームをひらく！'));
    await _pumpReady(tester);
    expect(find.text('✕ おわる'), findsOneWidget);

    // Close fullscreen modal back to letter sheet
    await tester.tap(find.text('✕ おわる'));
    await _pumpReady(tester);

    // Stamp as favorite (permanent offline save)
    await tester.tap(find.text('☆ とっておく（端末保存）'));
    await _pumpReady(tester);

    expect(find.text('★ とっておき済'), findsOneWidget);
    expect(find.text('⭐ たからばこ保存ずみ'), findsOneWidget);

    // Close letter dialog
    await tester.tap(find.text('とじる'));
    await _pumpReady(tester);

    // Switch to Favorites ("たからばこ") tab
    await tester.tap(find.text('たからばこ'));
    await _pumpReady(tester);

    expect(find.text('1 通'), findsOneWidget);
    expect(find.text('てくてくラン — ながら横スクロール'), findsOneWidget);
  });

  testWidgets('Archive genre filter and pop theme switcher work',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final prefs = await SharedPreferences.getInstance();
    final repo = LetterRepository(prefs: prefs);
    await tester.pumpWidget(PostBiyoriApp(repository: repo));
    await _pumpReady(tester);

    // Go to Archive tab
    expect(find.text('📬 ポストを開けて読む！'), findsOneWidget);
    await tester.tap(find.text('とどいた'));
    await _pumpReady(tester);
    expect(find.text('すべて'), findsOneWidget);

    // Ensure ミニゲーム chip is visible and tap it
    await tester.ensureVisible(find.text('ミニゲーム').first);
    await _pumpReady(tester);
    await tester.tap(find.text('ミニゲーム').first);
    await _pumpReady(tester);
    expect(find.text('スターレター60 — 1分ボスシューティング'), findsOneWidget);
    expect(find.text('おちてくる手紙キャッチ！15秒チャレンジ'), findsOneWidget);

    // Open Theme & Sync Settings sheet and switch to Toy Pop
    await tester.tap(find.text('🎨'));
    await _pumpReady(tester);
    expect(find.text('トイボックス'), findsOneWidget);

    await tester.tap(find.text('トイボックス'));
    await _pumpReady(tester);

    final savedTheme = await repo.loadTheme();
    expect(savedTheme, PopThemeId.toy);

    // Open reusable About / Credits / Licenses screen from settings sheet
    await tester.tap(find.text('📖 このアプリについて・クレジット・ライセンス'));
    await _pumpReady(tester);

    expect(find.text('このアプリについて'), findsOneWidget);
    expect(find.text('このアプリのコンセプト'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('使用ライブラリ・ライセンス'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('クレジット'), findsOneWidget);
    expect(find.text('プライバシーポリシー'), findsOneWidget);
    expect(find.text('使用ライブラリ・ライセンス'), findsOneWidget);
  });

  testWidgets('WebPhoneFrame shows mockup on wide desktop and full-bleed on mobile',
      (WidgetTester tester) async {
    final spec = kPopThemes[PopThemeId.sunny]!;

    // Wide desktop viewport -> phone frame + side caption rendered
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      WebPhoneFrame(
        theme: spec,
        forceShowForTest: true,
        child: const SizedBox(key: Key('inner_app')),
      ),
    );
    expect(find.byKey(const Key('inner_app')), findsOneWidget);
    expect(find.text('💡 ブラウザ版のあそびかた'), findsOneWidget);

    // Narrow mobile viewport -> full-bleed without desktop chrome
    tester.view.physicalSize = const Size(412, 915);
    await tester.pumpWidget(
      WebPhoneFrame(
        theme: spec,
        forceShowForTest: true,
        child: const SizedBox(key: Key('inner_app')),
      ),
    );
    expect(find.byKey(const Key('inner_app')), findsOneWidget);
    expect(find.text('💡 ブラウザ版のあそびかた'), findsNothing);
  });

  test('injectWebKeyboardBridge injects Space/WASD bridge cleanly once', () {
    const html = '<html><body><canvas></canvas></body></html>';
    final injected = injectWebKeyboardBridge(html);
    expect(injected, contains('data-post-biyori-kbd-bridge="1"'));
    expect(injected, contains("KeyW: 'ArrowUp'"));
    expect(injected, contains("code === 'Space'"));
    expect(injected.indexOf('data-post-biyori-kbd-bridge'),
        lessThan(injected.lastIndexOf('</body>')));
    // Idempotent: calling twice does not duplicate the script
    expect(injectWebKeyboardBridge(injected), equals(injected));
  });
}
