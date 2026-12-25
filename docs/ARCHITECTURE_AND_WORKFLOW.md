# 📮 ポスト日和 — 技術スタック・アーキテクチャ＆運用ワークフロー資料

最終更新日：2026年12月25日  
アプリ名：ポスト日和（パッケージ名：`com.yasuiyasuofactory.post_biyori`）

---

## 1. 全体アーキテクチャ（サーバーレス・維持費ゼロ構成）

```text
[コンテンツ制作]
  content/items/YYYY-MM-DD/ (letter.json + game.html 等)
      │  python3 tools/build_catalog.py --split-games
      ▼  AES-256-GCM 暗号化
  Google Drive (catalog.json / packages/*.json)
      │
      ▼  読み取り専用 doGet（HMAC-SHA256 ±10分署名検証）
  Google Apps Script (tools/gas_drive_relay.gs)
      │
      ▼  Secrets 管理 (GAS_URL / HMAC_SECRET / AES_KEY) ＋ AES 復号 ＋ CORS 制御 ＋ 5分キャッシュ
  Cloudflare Workers (workers/post-biyori-api/)
      │
      ▼  HTTPS JSON（クライアント側に秘密鍵ゼロ）
  Flutter アプリ（GitHub Pages ブラウザ版 / Android / iOS）
   ├ PC ブラウザ：スマホ風フレーム表示（スマホブラウザ・モバイルアプリは全画面）
   ├ ミニゲーム：Web は sandbox iframe / モバイルは WebView
   └ たからばこ（お気に入り）・テーマ設定：端末ローカル永続保存
```

---

## 2. 技術スタック一覧

| レイヤー | 採用技術・ライブラリ | 用途・ポイント |
|---|---|---|
| **フロントエンド基盤** | **Flutter / Dart**（Web・Android・iOS） | 単一コードベースでブラウザ版とモバイルアプリの両方に対応 |
| **UI / アニメーション** | `material_ui`, `flutter_animate`, `confetti`, `CustomPainter` | 3 種のポップ配色切替、オリジナルポスト絵（完全ベクター）、紙吹雪演出 |
| **ミニゲーム実行** | `webview_flutter`（Android/iOS） / `package:web` + `dart:ui_web`（Web） | 条件付き import でモバイルはサンドボックス WebView、Web は `<iframe srcdoc sandbox="allow-scripts">` |
| **ミニゲーム本体** | HTML5 Canvas + Vanilla JS + Web Audio API | 外部素材ゼロ・1 ファイル完結（プロシージャル合成音＆ベクター描画、`pointer` イベント対応） |
| **ローカル永続化** | `shared_preferences` | お気に入り（「たからばこ」）のオフライン丸ごと保存、既読・テーマ設定・キャッシュ |
| **API / プロキシ** | **Cloudflare Workers**（TypeScript + Web Crypto API + Wrangler 4） | ランタイム依存ゼロ（gzip 約 3 KiB）、Secrets 管理、CORS 制御、Cache API、Logs & Traces |
| **ストレージ / 中継** | **Google Drive + Google Apps Script** | 無料ファイル保管＋読み取り専用リレー |
| **暗号・署名** | **AES-256-GCM** / **HMAC-SHA256**（Node `crypto`, Web Crypto, `cryptography`, `crypto`） | Drive 上のデータ保護＋GAS 直叩き・リプレイ攻撃防止 |
| **アセット生成** | Flutter `dart:ui` (`PictureRecorder`) | `tools/generate_brand_assets.dart` で Play Store / Android Adaptive / iOS / Splash / Favicon を一括ベクター生成 |
| **自動化ツール** | Python 3 + Node.js | カタログビルド・暗号化、Android 署名鍵生成、本番エンドツーエンド疎通検証 |
| **CI / ホスティング** | **GitHub Actions + GitHub Pages** | `main` push で `flutter analyze` → `flutter test` → `flutter build web` → 自動公開 |

---

## 3. セキュリティ設計（多層防御）

1. **クライアント無鍵化**
   - `GAS_URL`・`HMAC_SECRET`・`AES_KEY` はすべて Cloudflare Workers の Secrets に隔離。
   - Flutter 側（ブラウザ JS バンドル・モバイルバイナリ）には公開 API URL（`--dart-define=REMOTE_CATALOG_URL`）のみを注入し、秘密鍵を一切埋め込まない。
2. **配信データ保護＆署名検証**
   - Drive 上の `catalog.json` / `packages/*.json` はすべて AES-256-GCM で暗号化。
   - GAS 側は `HMAC_SECRET` によるタイムスタンプ（±10 分以内）付き HMAC-SHA256 署名を検証し、直叩きや期限切れ URL を拒否。
3. **オリジン制限＆キャッシュ**
   - Workers 側で `ALLOWED_ORIGINS` に一致しないブラウザからのアクセスを `403` で拒否。
   - Cloudflare Cache API（デフォルト 5 分）で GAS の実行回数を保護し、レスポンスを高速化。
4. **ミニゲームのサンドボックス隔離**
   - Web 版：`sandbox="allow-scripts"` のみ（`allow-same-origin` を付与しない opaque origin で親アプリの DOM / `localStorage` へ干渉不可）。
   - モバイル版：`NavigationDelegate` で外部 URL への遷移をブロックし、JS ブリッジ未公開。
5. **リポジトリ保護**
   - 秘密鍵・署名鍵・ローカル設定（`secrets/`, `lib/config/delivery_secrets.dart`, `android/key.properties`, `*.jks`, `workers/**/.dev.vars`, `.agents/`）は `.gitignore` で完全除外。
   - 公開リポジトリには過去履歴を持たないクリーンな単一初期コミットから展開。

---

## 4. 日常の運用ワークフロー

### ① 新しいネタ・ミニゲームを追加して配信する（アプリ更新不要）
1. `content/items/YYYY-MM-DD/` に `letter.json`（ミニゲームなら `game.html` も）を作成。
2. カタログ生成＆暗号化を実行：
   ```bash
   python3 tools/build_catalog.py --split-games
   ```
3. 生成された `content/catalog.json` と `content/packages/*.json` を Google Drive の配信フォルダへアップロード。
4. 必要に応じて疎通＆復号を検証：
   ```bash
   python3 tools/verify_delivery.py --url "<GAS_URL>"
   ```
   → Workers のキャッシュ有効期限（最大 5 分）後、全ユーザーのブラウザ・アプリに新着が反映されます。

### ② アプリ本体の UI・機能を更新する
- **Web 版（GitHub Pages）**：
  1. コード修正後、`flutter analyze && flutter test` で検証。
  2. GitHub の `main` ブランチへ push すると `.github/workflows/deploy-pages.yml` が自動でテスト・Web ビルド・GitHub Pages 公開を実行。
- **Cloudflare Workers API**：
  1. `workers/post-biyori-api/` を修正。
  2. 型再生成・型チェック・テストを実行：
     ```bash
     cd workers/post-biyori-api
     npm run types && npm run typecheck && npm test
     ```
  3. 最小権限の Cloudflare API トークンを一時設定して `npm run deploy`。
- **Android アプリ（Play Store 再開時）**：
  1. `pubspec.yaml` の `version`（`versionName+versionCode`）を更新。
  2. 署名済み App Bundle をビルド：
     ```bash
     flutter build appbundle --release \
       --dart-define=REMOTE_CATALOG_URL=https://post-biyori-api.yasuiyasuofactory.workers.dev
     ```

---

## 5. 次作（make002 以降）へ再利用できる資産

- **アプリ情報・プライバシーポリシー・クレジット・OSS ライセンス画面テンプレート**
  - `lib/template/app_info_config.dart` / `lib/template/app_about_screen.dart`
  - 別アプリでは `lib/config/app_info.dart` とテーマ配色だけを差し替えて流用可能。
- **Web 限定スマホ風フレーム**
  - `lib/widgets/web_phone_frame.dart`（PC ではスマホモック表示、スマホブラウザ＆モバイルアプリでは自動フルスクリーン）。
- **Web / Mobile 両対応サンドボックスミニゲームプレイヤー**
  - `lib/widgets/mini_game_view.dart` / `mini_game_web_impl.dart` / `mini_game_web_stub.dart`。
- **維持費ゼロ配信パッケージ一式**
  - `tools/build_catalog.py` / `tools/gas_drive_relay.gs` / `tools/verify_delivery.py` / `workers/post-biyori-api/`。
- **アセット自動生成＆署名初期化スクリプト**
  - `tools/generate_brand_assets.dart` / `tools/init_android_signing.py` / `tools/init_secrets.py`。

---

## 6. 関連ドキュメント一覧

- `docs/PROJECT_NOTES.md`：コンセプト・設計ログ・技術メモ
- `docs/PUBLIC_RELEASE_GUIDE.md`：GitHub Pages＋Cloudflare Workers 公開手順
- `docs/DRIVE_SETUP.md`：Google Drive / Apps Script の設定・更新コマンド
- `docs/STORE_RELEASE_CHECKLIST.md`：Google Play ストア提出チェックリスト
- `docs/PRIVACY_POLICY.md` / `docs/privacy-policy.html`：プライバシーポリシー（Markdown / 静的 HTML）
