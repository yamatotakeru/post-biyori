# 📮 ポスト日和（make001）制作ノート＆設計ログ

作成開始日：2026年12月23日  
最終更新日：2026年12月25日  
正式アプリ名：`ポスト日和` / Android パッケージ名：`com.yasuiyasuofactory.post_biyori`  
公開ブラウザ版：https://yamatotakeru.github.io/post-biyori/

---

## 1. コンセプトと原点
- **テーマ**：「ネタで一時の安らぎを」
- **個人としての思い**：
  - AI を使ったコンテンツを自分の手で形にしてみたい。
  - AI を使って人生をちょっと楽しめる何かを作れないか、その試作品（技術・アイデアのアウトプットの場）として開発。
  - 売ることや売名は目的とせず、広告なし・無料・維持費ミニマムで長く楽しく続けられる形を目指す。
- **世界観・体験**：「**ポストに今日の手紙が届いている**」
  - 明るくポップなデザインと丸みのある動き。
  - 制作者がディレクターとして AI（スマホ版 Antigravity の Remote Control 等）と会話しながらネタを作り、OK を出すだけで配信され、利用者は開くだけで新しいネタ（ほっこり小話・シュールイラスト・ふしぎ短編・ミニゲーム）を楽しめる。
  - 気に入った手紙は **「たからばこ（お気に入り）」に端末内へ永続保存** でき、オフラインでもずっと見返せる（「落としきり」の安心感）。

---

## 2. 技術選定とアーキテクチャ
- **アプリ基盤**：**Flutter**（Web ブラウザ版メイン＋Android / iOS アプリ両対応）
  - 選定理由：明るくポップなカスタム UI・バウンス演出・紙吹雪（`confetti`、`flutter_animate`）と HTML5 ミニゲーム実行（モバイル：`webview_flutter`、Web：サンドボックス `<iframe>`）を 1 コードベースで作れるため。
  - 配色テーマ：**サニーポップ**（初期）／**パステルピクニック**／**トイボックス** の 3 種類をアプリ内からいつでも切替可能。
  - Web 限定 UX：PC / タブレットブラウザではスマホ風フレーム（`lib/widgets/web_phone_frame.dart`）に収め、スマホブラウザやモバイルアプリでは全画面表示。PC ブラウザのミニゲーム中は **WASD（移動）＋ Space（クリック）** のキーボードブリッジ（`lib/widgets/mini_game_web_bridge.dart`）が自動適用される。
- **サーバーレス・維持費ゼロ配信構成（現行：Cloudflare Workers + Workers KV）**：
  ```text
  [スマホ版 / PC 版 Antigravity で会話してネタ制作]
        │
  content/items/YYYY-MM-DD/（letter.json + game.html 等）
        │  python3 tools/publish_item.py <id>
        │  ├ AES-256-GCM で v2 2段暗号化（meta + payload）
        │  └ 管理者専用 ADMIN_HMAC_SECRET で署名付き POST
        ▼
  Cloudflare Workers（workers/post-biyori-api/）
        │  ├ Secrets: AES_KEY / ADMIN_HMAC_SECRET（クライアント側に秘密鍵ゼロ）
        │  ├ Workers KV（post-biyori-content / 専用 Namespace 完全隔離・無料枠）
        │  ├ 投稿・削除と同時にエッジキャッシュ即時パージ（約1秒反映）
        │  └ CORS オリジン制限（yamatotakeru.github.io 等）
        ▼
  Flutter アプリ（GitHub Pages ブラウザ版 / Android / iOS）
        ├ 起動時に最新カタログを取得（キャッシュあり）
        └ ★お気に入りは端末内に実体を永続保存
  ```
- **セキュリティ方針**：
  - **クライアント無鍵化**：暗号復号（`AES_KEY`）と管理者認証（`ADMIN_HMAC_SECRET`）をすべて Cloudflare Workers 側へ隔離。公開リポジトリおよびブラウザ JS バンドルには秘密鍵を一切含めない。
  - **専用ストレージ隔離**：初期プロトタイプでは Google Drive＋Apps Script を使用していたが、Drive 書き込み権限がドライブ全体へ広がる点を避けるため、専用 Namespace のみへ隔離できる **Cloudflare Workers KV（カード登録不要・無料プラン）** へ移行。
  - **ミニゲーム隔離**：Web は `sandbox="allow-scripts"`（`allow-same-origin` なし）、モバイルは外部遷移ブロック付き WebView で親アプリへの干渉を遮断。
  - **秘密ファイル除外**：`secrets/`、`android/key.properties`、`*.jks`、`workers/**/.dev.vars`、`.agents/` は `.gitignore` で除外。

---

## 3. コンテンツ共通フォーマット（アプリ更新なしで毎日違うネタを配信）
1 ネタ ＝ `content/items/<id>/letter.json`（＋必要に応じて `game.html`）

| `type` | 用途 | 特徴 |
|---|---|---|
| `story` | 小話・ほっこり・ふしぎ短編 | タイトル＋挿絵（または画像URL）＋本文＋追伸 |
| `visual` | 1枚絵・2コマ/4コマ・シュールネタ | イラスト中心＋キャプション |
| `interactive` | HTML5 ミニゲーム・診断・トイ | 1ファイル HTML をサンドボックス実行（モバイル：WebView / Web：iframe） |

### ミニゲームの表示オプション（`type: "interactive"`）
- `gameMode`: `"inline"`（便箋内で遊ぶ＋全画面拡大ボタンあり） / `"fullscreen"`（便箋の起動カードから全画面モーダルでガッツリ遊ぶ）
- `gameHeight`: インライン時の高さ（デフォルト `320`）
- **画面の向き方針**：気軽に片手で遊ぶ暇つぶしアプリのため、モバイルアプリは **縦画面固定** に統一。

---

## 4. 開発・検証で得た重要な技術メモ
1. **Android WebView の `localStorage` 問題**：
   - `loadHtmlString` に `baseUrl` を指定しないと `about:blank` 扱いとなり、`localStorage` 呼び出しで `SecurityError` が発生して JS が止まる。
   - 対策：仮想ローカルオリジン `baseUrl: 'https://postbiyori.local/'` を設定し、`NavigationDelegate` で外部遷移をブロック。ゲーム側も `try / catch` で保護（Web の `sandbox="allow-scripts"` でも安全に動作）。
2. **Flutter Web のマウスドラッグスクロール＆ミニゲーム操作**：
   - デフォルト `MaterialScrollBehavior` はマウスドラッグ無効のため、`PointerDeviceKind.mouse` を追加してスマホ同様に操作できるようにした。
   - Web ミニゲームは `<iframe srcdoc>` へ親ウィンドウからの `postMessage` キー転送＋軽量ブリッジを自動注入し、Space（クリック／ジャンプ）と WASD（上下左右＋仮想ドラッグ）に対応。
3. **ModalBottomSheet と `TextEditingController`**：
   - 不要な開発用 URL 入力欄を削除してシンプルな設定シートに統一。
4. **Flutter テストの `rootBundle` キャッシュ**：
   - 複数テスト間で `rootBundle.loadString` の `Future` が残るため、`setUp()` で `rootBundle.clear()` を呼ぶ。
5. **Workers KV の `metadata` 活用**：
   - `KV.put(key, encryptedV2Json, { metadata: { summary } })` により、`GET /?action=catalog` は `KV.list()` 1 回（数 ms）で全一覧を組み立て可能（950B 超過時のみ `get()` フォールバック）。

---

## 5. コンテンツ拡張アイデアメモ
- **1分シューティング系**：縦スクロール／横スクロール／スターフォックス風 3D ベクター。日替わりで「自機ショット種別・敵隊列・ボム演出・ボス攻撃パターン」が変わる構成。
- **ながら横スクロールアクション**：ワンタップ（Web は Space）で何も考えずに遊べるシンプルなエンドレスランナー。
- **将来の挑戦枠**：ミニ RPG・ダンジョン探索・分岐ノベル・画像生成を組み合わせた絵本風短編など。

---

## 6. 別アプリ（make002 以降）への再利用テンプレート構成
UI デザイン（配色テーマ）以外の「コンセプト・あそびかた・クレジット・プライバシーポリシー・OSS ライセンス画面」や Web スマホフレームは、他アプリでもそのまま流用できるようテンプレート化している：
- `lib/template/app_info_config.dart`：アプリ紹介・特徴・クレジット・プライバシーポリシー・ライブラリ情報の共通データ定義
- `lib/template/app_about_screen.dart`：共通レイアウトの「このアプリについて」画面（`showLicensePage` 連携・アイコン表示・プライバシーポリシー表示つき）
- `lib/config/app_info.dart`：アプリ固有の文言・クレジット定義（別アプリを作るときはここだけ書き換える）
- `lib/widgets/web_phone_frame.dart` / `lib/widgets/mini_game_view.dart`：Web スマホフレーム＆Web/Mobile 両対応ミニゲーム基盤

---

## 7. 日常のコンテンツ追加フロー（スマホ版 Antigravity 対応）
詳細は [CONTENT_PUBLISHING_WORKFLOW.md](./CONTENT_PUBLISHING_WORKFLOW.md) を参照。
1. スマホ版（または PC 版）Antigravity で会話しながら `content/items/YYYY-MM-DD/` に `letter.json`（ミニゲームなら `game.html` も）を作成。
2. ドライラン確認：`python3 tools/publish_item.py <id> --dry-run`
3. OK が出たら 1 コマンドで暗号化＆Workers KV へ即時公開（`catalog.json` 上書き不要）：
   ```bash
   python3 tools/publish_item.py <id>
   ```
4. 取り下げたいとき：`python3 tools/publish_item.py <id> --delete`
   - ※ KV の内容が一覧の正となり、★お気に入り（「たからばこ」）だけが端末に独立して永続保持される。

---

## 8. ストア公開・Web 公開準備
- アプリアイコン・Adaptive Icon・スプラッシュ・Web Favicon・フィーチャーグラフィックは、`tools/generate_brand_assets.dart` によりアプリ内オリジナルポスト絵から完全ベクター生成（第三者画像・絵文字フォント不使用）。
- Web 公開：GitHub Actions（`.github/workflows/deploy-pages.yml`）で自動ビルド＆GitHub Pages へ配信（[PUBLIC_RELEASE_GUIDE.md](./PUBLIC_RELEASE_GUIDE.md)）。
- Android 署名設定：`secrets/upload-keystore.jks`＋`android/key.properties`（`.gitignore` 除外済み、`tools/init_android_signing.py` で管理、手順は [STORE_RELEASE_CHECKLIST.md](./STORE_RELEASE_CHECKLIST.md)）。

---

## 9. 開発の経緯と試行錯誤ログ（なぜ今の構成になったか）

本プロジェクトは最初から現在の構成だったわけではなく、セキュリティ・維持費・運用しやすさの課題を一つずつ検証しながら以下の経緯で進化しました。

### ① Android アプリ公開準備と著作権クリアなアセット生成
- 仮称「ぽすと日和」から正式名 **「ポスト日和」**、パッケージ名 `com.yasuiyasuofactory.post_biyori` を決定。
- アプリアイコンに著作権リスクを残さないため、外部画像や OS 絵文字フォントを一切使わず、アプリ内で描画していたオリジナル `CustomPainter` のポスト絵をそのまま `dart:ui`（`PictureRecorder`）で高解像度ベクター書き出しする方式（`tools/generate_brand_assets.dart`）を採用。
- Android リリース用 `.aab` ビルド検証では、macOS 環境の `font-subset` 異常終了（`-9`）や `cmdline-tools` 欠如警告を踏んだが、`--no-tree-shake-icons` 指定および `.aab` 内部の署名証明書・デバッグシンボル分離（`BUNDLE-METADATA`）まで確認できた。

### ② 配布方針の転換：Android 単体 → GitHub Pages ブラウザ版＋アプリ両対応
- Google Play での Android アプリ公開ハードルを踏まえ、まず **GitHub Pages のブラウザ版** として誰でも遊べる形にしつつ、Android / iOS アプリ構成もそのまま維持する方針へ転換。
- Flutter Web 化にあたり、実機検証で以下の 4 つの壁を順に解消した：
  1. **ミニゲーム（`webview_flutter`）が Web 非対応**：条件付き import で Web 時のみ `<iframe srcdoc sandbox="allow-scripts">`（`allow-same-origin` を外した完全隔離）に切り替えることで、モバイル実装を壊さず両対応。
  2. **PC ブラウザの余白が大きすぎる問題**：`kIsWeb` かつ広い画面幅のときだけ `MaterialApp` ごとスマホ風フレームに収める設計にし、モーダルや全画面ミニゲームも枠内で完結（スマホブラウザ・アプリでは全画面）。
  3. **Web 版だけ画面内スクロールが効かない問題**：Flutter Web のデフォルト `ScrollBehavior` はマウスドラッグが無効だったため `PointerDeviceKind.mouse` を追加し、インライン `iframe` がホイールを吸収する点もボタン配置とスクロールバー表示で解消。
  4. **PC でのミニゲーム操作性**：配信済みミニゲームを 1 本ずつ書き換えずに済むよう、Web 版 `iframe` へ自動注入するキーボードブリッジ（Space＝クリック／長押しジャンプ、WASD＝上下左右＋仮想カーソル＆ドラッグ移動）を実装。

### ③ GitHub 公開に向けたセキュリティ徹底（無鍵化・履歴クリーン・最小権限）
- コードを GitHub Public で公開するにあたり、ブラウザの JS バンドルに `HMAC_SECRET` や `AES_KEY` を埋め込むと DevTools で容易に抽出されるため、**Cloudflare Workers を間に挟んで署名・復号をすべてサーバー側へ隔離（クライアント無鍵化）** する構成へ移行。
- 秘密鍵自体は一度も git 履歴に入っていなかったものの、初期コミットに旧 GAS URL・Drive フォルダ ID・ローカル絶対パスが残っていたため、**履歴を持たないクリーンな `public-main`（orphan ブランチ）** を作成して公開リポジトリを立ち上げた。
- Cloudflare デプロイ時に `wrangler login` が `billing:write` を含む広範な権限をまとめて要求する点に気づき、最小権限の原則から **カスタム API トークン**（および最新の Workers RBAC 権限体系）による安全なデプロイ運用へ整理。

### ④ スマホからの自動公開で踏んだ Google Drive の壁 → Cloudflare Workers KV への全面移行
- 「スマホ版 Antigravity（Remote Control）からチャットでネタを相談 → OK を出したら自動生成＆1 ファイル追記デプロイ」を目指し、当初は Google Apps Script に管理者署名付き `doPost` と `packages/` の v2 追記スキャンを追加した。
- しかし検証の結果、**Google Drive / Apps Script（`DriveApp`）は書き込み処理を 1 行でも入れると「特定フォルダのみ」ではなく Google Drive 全体へのフル編集権限を要求する仕様** であることが判明。
- 個人の Google Drive 全体への編集権限は渡したくないというセキュリティ判断から、データ保管先を **Cloudflare Workers KV（無料枠 1 GB・カード登録不要・専用 Namespace 完全隔離）** へ全面移行した。
- 結果として Google Drive / GAS の権限と依存を完全に撤去でき、KV の `metadata` による List 1 回での高速カタログ生成と、投稿・削除時のエッジキャッシュ即時パージ（約 1 秒反映）まで実現できた。

### ⑤ Android Studio ビルド時の「オフライン版になる」落とし穴の解消
- 公開リポ化時にデフォルト API URL を空文字にしていたため、Android Studio から追加引数なしでビルドするとオフライン版（同梱 6 通のみ）で起動する現象が発生。
- Workers API URL 自体は秘密鍵を含まない公開エンドポイントであるため、これをデフォルト値に設定し、あわせて旧端末に残った廃止済み GAS URL を自動スキップするガードを追加。これにより Web・Android のどちらも引数なしで常に最新 KV 配信へ繋がる構成に統一した。

