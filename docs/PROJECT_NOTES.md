# 📮 ポスト日和（make001）制作ノート＆設計ログ

作成開始日：2026年12月23日  
正式アプリ名：`ポスト日和` / Android パッケージ名：`com.yasuiyasuofactory.post_biyori`

---

## 1. コンセプトと原点
- **テーマ**：「ネタで一時の安らぎを」
- **個人としての思い**：
  - AI を使ったコンテンツを自分の手で形にしてみたい。
  - AI を使って人生をちょっと楽しめる何かを作れないか、その試作品（技術・アイデアのアウトプットの場）として開発。
  - 売ることや売名は目的とせず、広告なし・無料・維持費ミニマムで長く楽しく続けられる形を目指す。
- **世界観・体験**：「**ポストに今日の手紙が届いている**」
  - 明るくポップなデザインと丸みのある動き。
  - 日によって自分がディレクターとして AI に生成指示を出し、決まった置き場に更新すると、アプリ利用者は開くだけで新しいネタ（ほっこり小話・シュールイラスト・ふしぎ短編・ミニゲーム）を楽しめる。
  - 気に入った手紙は **「たからばこ（お気に入り）」に端末内へ永続保存** でき、オフラインでもずっと見返せる（「落としきり」の安心感）。

---

## 2. 技術選定とアーキテクチャ
- **アプリ基盤**：**Flutter**（Android メイン、Google Play 公開視野・将来 iOS 対応も可能）
  - 選定理由：明るくポップなカスタム UI・バウンス演出・紙吹雪（`confetti`、`flutter_animate`）と HTML5 ミニゲーム実行（`webview_flutter`）が作りやすいため。
  - 配色テーマ：**サニーポップ**（初期）／**パステルピクニック**／**トイボックス** の 3 種類をアプリ内からいつでも切替可能。
- **サーバーレス・維持費ゼロ配信構成**：
  ```text
  [AI へ指示して制作]
        │
  content/items/YYYY-MM-DD/（letter.json + game.html 等）
        │  python3 tools/build_catalog.py
        ▼
  content/catalog.json ──▶ Google Drive (Public/app-sp/make001/)
                                   │
                        Google Apps Script (無料・固定URL)
                        tools/gas_drive_relay.gs
                                   │
                                   ▼
                           Android アプリ本体
                   ├ 起動時に最新カタログを取得（キャッシュあり）
                   └ ★お気に入りは端末内に実体を永続保存
  ```
- **Google Drive の権限・セキュリティ方針**：
  - Google Drive 側：`Public/app-sp` は非公開（制限付き）、`Public/app-sp/make001` のみ共有設定。
  - Antigravity 側：`drive.file` スコープのみ（既存ファイルは見えない安全な状態）＋ `.agents/rules/gdrive-scope.md` で操作範囲を明文化。
  - **配信データ保護（二重防御）**：
    - `content/catalog.json` と `content/packages/*.json` は `tools/build_catalog.py` で **AES-256-GCM 暗号化** して Drive へ配置（直接見られても解読不可）。
    - アプリ → GAS 間の通信は **現在時刻（±10分以内）＋ `HMAC-SHA256` 署名** を毎回付与し、GAS 側（読み取り専用 `doGet` のみ）で検証。ブラウザ直叩きや期限切れURLの再利用を拒否。
    - 秘密鍵（`secrets/delivery_keys.json`・`lib/config/delivery_secrets.dart`）は `.gitignore` で除外し、GAS 側は Apps Script の **スクリプト プロパティ (`HMAC_SECRET`)** に保持。
  - GAS のコード更新時は「デプロイを管理 → 新バージョン」で URL 維持。将来アクセスが増えても URL 1 行差し替えで Cloudflare R2 / Workers へ移行可能。

---

## 3. コンテンツ共通フォーマット（アプリ更新なしで毎日違うネタを配信）
1 ネタ ＝ `content/items/<id>/letter.json`（＋必要に応じて `game.html`）

| `type` | 用途 | 特徴 |
|---|---|---|
| `story` | 小話・ほっこり・ふしぎ短編 | タイトル＋挿絵（または画像URL）＋本文＋追伸 |
| `visual` | 1枚絵・2コマ/4コマ・シュールネタ | イラスト中心＋キャプション |
| `interactive` | HTML5 ミニゲーム・診断・トイ | 1ファイル HTML をサンドボックス WebView で実行 |

### ミニゲームの表示オプション（`type: "interactive"`）
- `gameMode`: `"inline"`（便箋内で遊ぶ＋拡大ボタンあり） / `"fullscreen"`（便箋の起動カードから全画面モーダルでガッツリ遊ぶ）
- `gameHeight`: インライン時の高さ（デフォルト `320`）
- **画面の向き方針**：気軽に片手で遊ぶ暇つぶしアプリのため、**アプリ全体を縦画面固定**（横画面切替は廃止）に統一。

---

## 4. 開発・検証で得た重要な技術メモ
1. **Android WebView の `localStorage` 問題**：
   - `loadHtmlString` に `baseUrl` を指定しないと `about:blank` 扱いとなり、`localStorage` 呼び出しで `SecurityError` が発生して JS が止まる。
   - 対策：仮想ローカルオリジン `baseUrl: 'https://postbiyori.local/'` を設定し、`NavigationDelegate` で外部遷移をブロック。ゲーム側も `try / catch` で保護。
2. **スクロール内の WebView 操作性**：
   - `WebViewWidget` に `EagerGestureRecognizer` を指定して親スクロールへのタッチ奪取を防止。
3. **ModalBottomSheet と `TextEditingController`**：
   - シートの閉じアニメーション中に `dispose()` すると例外が出るため、不要な開発用 URL 入力欄を削除してシンプルな設定シートに変更。
4. **Flutter テストの `rootBundle` キャッシュ**：
   - 複数テスト間で `rootBundle.loadString` の `Future` が前のテストゾーンに残るため、`setUp()` で `rootBundle.clear()` を呼ぶ。
5. **履歴管理**：
   - `post_biyori` を git 管理（`main` ブランチ）にし、`content/items/*` と `catalog.json` の変更履歴を常に追えるようにした。

---

## 5. コンテンツ拡張アイデアメモ
- **1分シューティング系**：縦スクロール／横スクロール／スターフォックス風 3D ベクター。日替わりで「自機ショット種別・敵隊列・ボム演出・ボス攻撃パターン」が変わる構成。
- **ながら横スクロールアクション**：Google 恐竜ゲームのように、ワンタップで何も考えずに遊べるシンプルなエンドレスランナー。
- **将来の挑戦枠**：ミニ RPG・ダンジョン探索・分岐ノベル・画像生成を組み合わせた絵本風短編など。

---

## 6. 別アプリ（make002 以降）への再利用テンプレート構成
UI デザイン（配色テーマ）以外の「コンセプト・あそびかた・クレジット・使用ライブラリ・OSS ライセンス画面」は、他アプリでもそのまま流用できるようテンプレート化している：
- `lib/template/app_info_config.dart`：アプリ紹介・特徴・クレジット・プライバシーポリシー・ライブラリ情報の共通データ定義
- `lib/template/app_about_screen.dart`：共通レイアウトの「このアプリについて」画面（`showLicensePage` 連携・アイコンアセット・プライバシーポリシー表示つき）
- `lib/config/app_info.dart`：アプリ固有の文言・クレジット定義（別アプリを作るときはここだけ書き換える）

---

## 8. ストア公開・リリース準備
- アプリアイコン・Adaptive Icon・スプラッシュ・Play Store フィーチャーグラフィックは、`tools/generate_brand_assets.dart` によりアプリ内オリジナルポスト絵から完全ベクター生成（第三者画像・絵文字フォント不使用）。
- Android 署名設定：`secrets/upload-keystore.jks`＋`android/key.properties`（いずれも `.gitignore` 除外済み、`tools/init_android_signing.py` で管理）。
- 公開手順・Google Play Console 回答ガイド：`docs/STORE_RELEASE_CHECKLIST.md`、プライバシーポリシー：`docs/PRIVACY_POLICY.md` / `docs/privacy-policy.html`。

---

## 7. 日常のコンテンツ追加フロー
1. `content/items/YYYY-MM-DD/` に `letter.json`（ミニゲームなら `game.html` も）を作成。
2. カタログをビルド：
   - 通常（1ファイル入れ替え）：`python3 tools/build_catalog.py`
   - ミニゲーム等を個別DLに分離（肥大化防止）：`python3 tools/build_catalog.py --split-games`（または `--split`）
   - アプリ同梱の初回オフラインサンプルも更新したいときだけ `--sync-bundled` を併用。
3. `git commit` で履歴を残す。
4. `content/catalog.json` を Google Drive の `Public/app-sp/make001/` へ上書きアップロード（分割配信時は `content/packages/<id>.json` も `make001/packages/` へ配置）すれば配信完了！
   - ※ Drive 同期後は Drive の `catalog.json` が一覧の正となり、★お気に入り（「たからばこ」）だけが端末に独立して永続保持される。
