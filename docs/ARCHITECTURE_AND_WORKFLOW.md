# 📮 ポスト日和 — 技術スタック・アーキテクチャ＆運用ワークフロー資料

最終更新日：2026年12月25日  
アプリ名：ポスト日和（パッケージ名：`com.yasuiyasuofactory.post_biyori`）  
公開ブラウザ版：https://yamatotakeru.github.io/post-biyori/

---

## 1. 全体アーキテクチャ（サーバーレス・維持費ゼロ構成）

```text
[コンテンツ制作（PC / スマホ版 Antigravity Remote Control）]
  content/items/YYYY-MM-DD/ (letter.json + game.html 等)
      │  python3 tools/publish_item.py <id>
      │  ├ AES-256-GCM で v2 2段暗号化 (meta + payload)
      │  └ 管理者専用 ADMIN_HMAC_SECRET 署名付き POST
      ▼
  Cloudflare Workers (workers/post-biyori-api/)
      │  ├ Workers KV (post-biyori-content / 専用 Namespace 完全隔離・無料枠)
      │  ├ Secrets: AES_KEY / ADMIN_HMAC_SECRET
      │  ├ 投稿・削除と同時にエッジキャッシュ即時パージ（約1秒反映）
      │  └ CORS オリジン制限 (https://yamatotakeru.github.io 等)
      ▼  HTTPS JSON（クライアント側に秘密鍵ゼロ）
  Flutter アプリ（GitHub Pages ブラウザ版 / Android / iOS）
   ├ PC ブラウザ：スマホ風フレーム表示＋WASD/Space キーボード対応
   ├ スマホブラウザ・モバイルアプリ：全画面表示
   ├ ミニゲーム：Web は sandbox iframe / モバイルは WebView
   └ たからばこ（お気に入り）・テーマ設定：端末ローカル永続保存
```

---

## 2. 技術スタック一覧

| レイヤー | 採用技術・ライブラリ | 用途・ポイント |
|---|---|---|
| **フロントエンド基盤** | **Flutter / Dart**（Web・Android・iOS） | 単一コードベースでブラウザ版とモバイルアプリの両方に対応 |
| **UI / アニメーション** | `material_ui`, `flutter_animate`, `confetti`, `CustomPainter` | 3 種のポップ配色切替、オリジナルポスト絵（完全ベクター）、紙吹雪演出 |
| **ミニゲーム実行** | `webview_flutter`（Android/iOS） / `package:web` + `dart:ui_web`（Web） | 条件付き import でモバイルはサンドボックス WebView、Web は `<iframe srcdoc sandbox="allow-scripts">`＋Space/WASD ブリッジ |
| **ミニゲーム本体** | HTML5 Canvas + Vanilla JS + Web Audio API | 外部素材ゼロ・1 ファイル完結（プロシージャル合成音＆ベクター描画、`pointer` イベント対応） |
| **ローカル永続化** | `shared_preferences` | お気に入り（「たからばこ」）のオフライン丸ごと保存、既読・テーマ設定・キャッシュ |
| **API / ストレージ** | **Cloudflare Workers + Workers KV**（TypeScript / Web Crypto / Wrangler 4） | ランタイム依存ゼロ（gzip 約 5 KiB）、カード不要の無料枠（1 GB / 読取 10万回・書込 1000回/日）、List 1 回での高速カタログ生成、Cache API、Logs & Traces |
| **暗号・署名** | **AES-256-GCM** / **HMAC-SHA256**（Node `crypto`, Web Crypto, `cryptography`, `crypto`） | KV 内ペイロードの暗号化保護＋管理者投稿エンドポイントの署名・ハッシュ検証 |
| **アセット生成** | Flutter `dart:ui` (`PictureRecorder`) | `tools/generate_brand_assets.dart` で Play Store / Android Adaptive / iOS / Splash / Favicon を一括ベクター生成 |
| **自動化ツール** | Python 3 + Node.js | 1 コマンド暗号化＆KV 自動公開（`publish_item.py`）、署名鍵初期化（`init_secrets.py`, `init_android_signing.py`） |
| **CI / ホスティング** | **GitHub Actions + GitHub Pages** | `main` push で `flutter analyze` → `flutter test` → `flutter build web` → 自動公開 |

---

## 3. セキュリティ設計（多層防御）

1. **クライアント無鍵化**
   - `AES_KEY`・`ADMIN_HMAC_SECRET` はすべて Cloudflare Workers の Secrets に隔離。
   - Flutter 側（ブラウザ JS バンドル・モバイルバイナリ）には公開 API URL のみを持ち、秘密鍵は一切含めない。
2. **専用ストレージ隔離＆暗号化**
   - 個人の Google Drive 等には一切アクセスせず、Cloudflare Workers KV の専用 Namespace（`post-biyori-content`）のみを使用。
   - KV 内の本体データは AES-256-GCM で暗号化した v2 パッケージとして保存。
3. **管理者投稿エンドポイント保護**
   - `POST /admin/publish`・`POST /admin/delete` は `ADMIN_HMAC_SECRET` によるタイムスタンプ（±5 分以内）＋本文 SHA-256 ハッシュの定数時間 HMAC 検証（Web Crypto `verify`）を通過したリクエストのみ受理。
4. **オリジン制限＆キャッシュ**
   - Workers 側で `ALLOWED_ORIGINS` に一致しないブラウザからのアクセスを `403` で拒否。
   - Cloudflare Cache API（5 分）＋投稿・削除時の即時キャッシュパージで高速かつ即時反映を実現。
5. **ミニゲームのサンドボックス隔離**
   - Web 版：`sandbox="allow-scripts"` のみ（`allow-same-origin` なしの opaque origin で親アプリの DOM / `localStorage` へ干渉不可）。
   - モバイル版：`NavigationDelegate` で外部 URL への遷移をブロックし、JS ブリッジ未公開。
6. **リポジトリ保護**
   - 秘密鍵・署名鍵・ローカル設定（`secrets/`, `android/key.properties`, `*.jks`, `workers/**/.dev.vars`, `.agents/`）は `.gitignore` で完全除外。
   - 公開リポジトリは過去履歴を持たないクリーンな `public-main` ブランチから展開。

---

## 4. 日常の運用ワークフロー

### ① 新しいネタ・ミニゲームを追加して配信する（アプリ更新不要・約 1 秒反映）
スマホ版（または PC 版）Antigravity で会話しながら制作し、OK が出たら 1 コマンドで公開：
```bash
# 1. ローカル検証（暗号化・復号セルフテスト）
python3 tools/publish_item.py 2026-12-26 --dry-run

# 2. Workers KV へ即時公開＆エッジキャッシュ自動クリア
python3 tools/publish_item.py 2026-12-26

# （取り下げたいとき）
python3 tools/publish_item.py 2026-12-26 --delete

# （全ネタ一括同期したいとき）
python3 tools/publish_item.py --all
```

### ② アプリ本体の UI・機能を更新する
- **Web 版（GitHub Pages）**：
  1. コード修正後、`flutter analyze && flutter test` で検証。
  2. `git push origin public-main:main` で `.github/workflows/deploy-pages.yml` が自動テスト・ビルド・GitHub Pages 公開を実行。
- **Cloudflare Workers API**：
  1. `workers/post-biyori-api/` を修正。
  2. `cd workers/post-biyori-api && npm run types && npm run typecheck && npm test`
  3. `npm run deploy`
- **Android / iOS アプリ**：
  - デフォルトで公開 Workers KV API に接続する設定済みのため、Android Studio の実行ボタンや `flutter build appbundle --release` でそのまま最新オンライン版が動作します。

---

## 5. 次作（make002 以降）へ再利用できる資産

- **アプリ情報・プライバシーポリシー・クレジット・OSS ライセンス画面テンプレート**
  - `lib/template/app_info_config.dart` / `lib/template/app_about_screen.dart`
  - 別アプリでは `lib/config/app_info.dart` とテーマ配色だけを差し替えて流用可能。
- **Web 限定スマホ風フレーム**
  - `lib/widgets/web_phone_frame.dart`（PC ではスマホモック表示、スマホブラウザ＆モバイルアプリでは自動フルスクリーン）。
- **Web / Mobile 両対応サンドボックスミニゲームプレイヤー＋キーボードブリッジ**
  - `lib/widgets/mini_game_view.dart` / `mini_game_web_impl.dart` / `mini_game_web_bridge.dart`。
- **維持費ゼロ配信パッケージ一式**
  - `workers/post-biyori-api/` ＋ `tools/publish_item.py` ＋ `tools/init_secrets.py`。
- **アセット自動生成＆署名初期化スクリプト**
  - `tools/generate_brand_assets.dart` / `tools/init_android_signing.py`。

---

## 6. 関連ドキュメント一覧

- `README.md`：プロジェクト概要・クイックスタート
- `docs/PROJECT_NOTES.md`：コンセプト・設計ログ・技術メモ
- `docs/CONTENT_PUBLISHING_WORKFLOW.md`：スマホ版 Antigravity からの自動生成＆Workers KV 公開ガイド
- `docs/PUBLIC_RELEASE_GUIDE.md`：GitHub Pages＋Cloudflare Workers 公開手順
- `docs/STORE_RELEASE_CHECKLIST.md`：Google Play ストア提出チェックリスト
- `docs/PRIVACY_POLICY.md` / `docs/privacy-policy.html`：プライバシーポリシー（Markdown / 静的 HTML）
- `docs/DRIVE_SETUP.md`：旧 Google Drive＋GAS 構成のアーカイブ資料
