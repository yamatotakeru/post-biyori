# 🌐 GitHub Pages（ブラウザ版）＋ Cloudflare Workers 公開ガイド

「ポスト日和」を **秘密鍵ゼロのクリーンな公開リポジトリ** として GitHub Pages で配信し、裏側の Google Drive / Apps Script 認証と復号を Cloudflare Workers へ分離する完全手順です（Android / iOS アプリ構成もそのまま維持されます）。

---

## アーキテクチャ全体像

```text
[ブラウザ (GitHub Pages) / Android・iOS アプリ]
   │  ※ 秘密鍵ゼロ（公開コードに機密情報なし）
   ▼  GET https://post-biyori-api.<subdomain>.workers.dev/?action=catalog
[Cloudflare Workers: workers/post-biyori-api/]
   │  ├ Secrets: GAS_URL / HMAC_SECRET / AES_KEY（すべて Cloudflare 側で保管）
   │  ├ CORS 制限（自分の GitHub Pages オリジンのみ許可）
   │  ├ 5分キャッシュ（GAS 実行数保護＆高速化）
   │  └ GAS へ HMAC-SHA256 署名して取得 → AES-256-GCM 復号 → JSON 返却
   ▼
[Google Apps Script: tools/gas_drive_relay.gs]
   │  └ 読み取り専用（HMAC_SECRET 検証＋DRIVE_FOLDER_ID 参照）
   ▼
[Google Drive (暗号化済み catalog.json / packages/*.json)]
```

---

## Step 1. Cloudflare Workers のデプロイ（約3分）

```bash
cd workers/post-biyori-api
npm install

# 1. Cloudflare アカウントにログイン
npx wrangler login

# 2. 先に Worker 本体を初回デプロイ（作成）
npm run deploy

# 3. Worker 作成後に秘密情報 3 つを Cloudflare Secrets に登録（対話入力で貼り付け）
npx wrangler secret put GAS_URL       # https://script.google.com/macros/s/.../exec
npx wrangler secret put HMAC_SECRET   # secrets/delivery_keys.json の hmacSecret
npx wrangler secret put AES_KEY       # secrets/delivery_keys.json の aesKeyBase64
```

続いて `workers/post-biyori-api/wrangler.jsonc` の `ALLOWED_ORIGINS` に自分の GitHub Pages オリジンを追加します：

```jsonc
"vars": {
  "ALLOWED_ORIGINS": "https://<YOUR_GITHUB_USERNAME>.github.io,http://localhost:*,http://127.0.0.1:*",
  "CACHE_TTL_SECONDS": "300"
}
```

設定したらデプロイして動作確認します：

```bash
npm run types
npm run typecheck
npm test
npm run deploy
```

デプロイ後に表示される URL（例：`https://post-biyori-api.<subdomain>.workers.dev`）を確認：
```bash
curl -fsS https://post-biyori-api.<subdomain>.workers.dev/health
# -> {"ok":true,"service":"post-biyori-api"}
```

---

## Step 2. GitHub 公開前のセキュリティ確認＆履歴クリーン化

> ⚠️ **重要**：過去のローカル開発コミット履歴には、移行前の GAS URL・Drive フォルダ ID・ローカルの絶対パスなどが含まれています。GitHub Public リポジトリへ push する際は、**過去履歴を持ち込まないクリーンな新規初期コミット（orphan ブランチ）** で公開するのが最も確実です。

### 公開前にチェックする項目
1. **秘密ファイルが除外されていること**（`.gitignore` 済み）：
   - `secrets/`（`delivery_keys.json`, `upload-keystore.jks`）
   - `lib/config/delivery_secrets.dart`
   - `android/key.properties`
   - `workers/post-biyori-api/.dev.vars`
2. **コード内に機密 ID が残っていないこと**：
   - `lib/config/delivery_config.dart` → `--dart-define=REMOTE_CATALOG_URL` 参照のみ
   - `lib/services/delivery_crypto.dart` → `--dart-define` 参照のみ（`delivery_secrets.dart` 依存なし）
   - `tools/gas_drive_relay.gs` → `DRIVE_FOLDER_ID` / `HMAC_SECRET` ともスクリプトプロパティ参照
3. **公開ポリシーに応じて見直すファイル**：
   - `.agents/rules/gdrive-scope.md`：Drive フォルダ ID が記載されているため、公開リポジトリからは除外（削除または `.gitignore`）を推奨
   - `docs/PROJECT_NOTES.md`：ローカルの絶対パス（`/Users/...`）が含まれるため、公開リポに含める場合は削除または相対パス化
   - `content/items/`・`content/catalog.json`・`content/packages/`：ネタのソースを非公開にしたい場合は公開リポから除外（`.gitignore` 追加）
   - `lib/config/app_info.dart`：制作者表記（本名／ハンドル名）を公開向けに調整

### 履歴ゼロでクリーンな公開ブランチを作って push する手順
```bash
# 現在の作業ツリーから「履歴を持たない」公開専用ブランチを作成
git checkout --orphan public-main

# 公開リポから除外したい内部メモ等があればここで外す（例）
# git rm --cached .agents/rules/gdrive-scope.md
# git rm -r --cached content/

# 機密情報・個人パスが混入していないか最終チェック
git grep -nE "script\.google\.com/macros/s/[A-Za-z0-9_-]{20,}|BEGIN PRIVATE KEY|/Users/|hmacSecret|aesKeyBase64" -- ':!tools/*' ':!docs/DRIVE_SETUP.md' ':!docs/PUBLIC_RELEASE_GUIDE.md' || echo "CLEAN!"

# クリーンな単一初期コミットを作成して公開リポの main へ push
git commit -m "Initial public release: Post Biyori (Flutter Web/Android + Cloudflare Workers API)"
git remote add origin https://github.com/<YOUR_GITHUB_USERNAME>/<REPO_NAME>.git
git push -u origin public-main:main
```

---

## Step 3. GitHub Pages の有効化（自動デプロイ）

1. GitHub リポジトリの **Settings → Secrets and variables → Actions → Variables** タブを開く。
2. **New repository variable** で以下を登録：
   - Name: `REMOTE_CATALOG_URL`
   - Value: `https://post-biyori-api.<subdomain>.workers.dev`（Step 1 でデプロイした Workers URL）
3. **Settings → Pages → Build and deployment → Source** を **GitHub Actions** に変更。
4. `main` ブランチへ push（または Actions タブから **Deploy Post Biyori Web to GitHub Pages** を手動実行）すると自動ビルド＆公開されます！
   - アプリ URL：`https://<YOUR_GITHUB_USERNAME>.github.io/<REPO_NAME>/`
   - プライバシーポリシー URL：`https://<YOUR_GITHUB_USERNAME>.github.io/<REPO_NAME>/privacy-policy.html`

---

## ローカルでブラウザ版・Android 版を確認するコマンド

```bash
# ローカルブラウザで確認（PC 画面では自動でスマホ風フレーム表示）
flutter run -d chrome --dart-define=REMOTE_CATALOG_URL=http://127.0.0.1:8787

# Android リリースビルド（同じ Cloudflare Workers API を利用）
flutter build appbundle --release \
  --dart-define=REMOTE_CATALOG_URL=https://post-biyori-api.<subdomain>.workers.dev
```
