# 📮 ポスト日和

**「ネタで一時の安らぎを」** をコンセプトにした、広告なし・完全無料のひとやすみアプリ（Flutter Web / Android / iOS）です。  
ポストを開けると、AI と一緒に制作したほっこり小話・シュールな一言・ふしぎ短編・片手ミニゲームが届きます。

🌐 **ブラウザ版（GitHub Pages）**：https://yamatotakeru.github.io/post-biyori/

---

## 主な機能
- **ポスト開封体験**：新着が届くとポストの旗が上がり、封筒が揺れて開封時に紙吹雪が舞います。
- **3 種類のポップ配色テーマ**（右上の 🎨 からいつでも切替）：サニーポップ（初期）／パステルピクニック／トイボックス
- **3 つのコンテンツ型**：
  - `story`（小話・短編＋挿絵）
  - `visual`（イラスト・シュールネタ）
  - `interactive`（1 ファイル完結の HTML5 ミニゲームをサンドボックス実行）
- **ブラウザ版ならではの操作性**：
  - PC ブラウザではスマホ風フレーム内に表示（スマホブラウザ・モバイルアプリでは全画面表示）
  - ミニゲームはタッチ／マウスに加え、PC ブラウザでは **WASD（移動）＋ Space（クリック／ジャンプ）** 操作にも対応
- **たからばこ（お気に入り永続保存）**：★を押した手紙は本文・ミニゲームごと端末ローカルに保存され、オフラインでもずっと見返せます。
- **サーバーレス・維持費ゼロ配信**：Cloudflare Workers + Workers KV に AES-256-GCM 暗号化して保管し、クライアント側には秘密鍵を一切持たせません。

---

## 技術スタック（概要）
- **アプリ本体**：Flutter / Dart（Web・Android・iOS）
- **配信 API / ストレージ**：Cloudflare Workers（TypeScript / Web Crypto）＋ Workers KV（Free プラン）
- **セキュリティ**：AES-256-GCM 暗号化、管理者投稿用 HMAC-SHA256 署名検証、CORS オリジン制限、サンドボックス実行（`sandbox="allow-scripts"` / 外部遷移ブロック WebView）
- **CI / ホスティング**：GitHub Actions ＋ GitHub Pages

---

## ドキュメント
- 📘 **[docs/PROJECT_NOTES.md](docs/PROJECT_NOTES.md)** — コンセプト・設計ログ・技術メモ・試行錯誤と構成変遷の経緯
- 🏗️ **[docs/ARCHITECTURE_AND_WORKFLOW.md](docs/ARCHITECTURE_AND_WORKFLOW.md)** — 技術スタック一覧・セキュリティ設計・運用ワークフローまとめ
- 📮 **[docs/CONTENT_PUBLISHING_WORKFLOW.md](docs/CONTENT_PUBLISHING_WORKFLOW.md)** — スマホ版 Antigravity からのネタ自動生成＆Workers KV 即時公開ガイド
- 🌐 **[docs/PUBLIC_RELEASE_GUIDE.md](docs/PUBLIC_RELEASE_GUIDE.md)** — Cloudflare Workers デプロイ＆GitHub Pages 公開手順
- 🔒 **[docs/PRIVACY_POLICY.md](docs/PRIVACY_POLICY.md)** — プライバシーポリシー（静的 HTML 版：[docs/privacy-policy.html](docs/privacy-policy.html)）
- 🚀 **[docs/STORE_RELEASE_CHECKLIST.md](docs/STORE_RELEASE_CHECKLIST.md)** — Android / Google Play 公開準備チェックリスト

---

## 開発・テスト・公開コマンド

```bash
# 依存取得・静的解析・テスト
flutter pub get
flutter analyze
flutter test

# ローカルブラウザ / Android で起動（デフォルトで公開 Workers KV API に接続）
flutter run -d chrome
flutter run

# Web / Android リリースビルド
flutter build web --release
flutter build appbundle --release

# 新ネタ 1 通を暗号化して Workers KV へ即時公開（エッジキャッシュも自動クリア）
python3 tools/publish_item.py <YYYY-MM-DD>

# Workers API の型生成・型チェック・テスト
cd workers/post-biyori-api && npm run types && npm run typecheck && npm test
```

---

## ライセンス
[MIT License](LICENSE) — Copyright (c) 2026 MASASHI SASABUCHI (Yasui Yasuo Factory)
