# 🌐 GitHub Pages（ブラウザ版）＋ Cloudflare Workers KV 公開ガイド

「ポスト日和」を **秘密鍵ゼロのクリーンな公開リポジトリ** として GitHub Pages で配信し、コンテンツ保管・復号・即時公開を Cloudflare Workers + Workers KV に集約する完全手順です（Android / iOS アプリ構成もそのまま維持されます）。

---

## アーキテクチャ全体像

```text
[ブラウザ (GitHub Pages) / Android・iOS アプリ]
   │  ※ 秘密鍵ゼロ（公開コードに機密情報なし）
   ▼  GET https://post-biyori-api.yasuiyasuofactory.workers.dev/?action=catalog
[Cloudflare Workers: workers/post-biyori-api/]
   │  ├ Secrets: AES_KEY / ADMIN_HMAC_SECRET（すべて Cloudflare 側で保管）
   │  ├ Workers KV Binding: CONTENT_KV（専用 Namespace 完全隔離）
   │  ├ CORS 制限（https://yamatotakeru.github.io 等のみ許可）
   │  └ 5分エッジキャッシュ（投稿・削除時は即時パージ）
   ▼
[Cloudflare Workers KV: post-biyori-content]
      └ 1ネタ = 1キー（item:<id>、AES-256-GCM 暗号化済み v2 パッケージ）
```

---

## Step 1. Cloudflare Workers + KV のデプロイ

1. Cloudflare ダッシュボード（**Storage & Databases → Workers KV → Create a namespace**）で専用 Namespace を作成し、Namespace ID を `workers/post-biyori-api/wrangler.jsonc` の `kv_namespaces` へ設定。
2. `workers/post-biyori-api/wrangler.jsonc` の `ALLOWED_ORIGINS` に自分の GitHub Pages オリジンを設定（例：`https://yamatotakeru.github.io,http://localhost:*,http://127.0.0.1:*`）。
3. デプロイ＆Secrets 登録（`AES_KEY` と `ADMIN_HMAC_SECRET`）：

```bash
cd workers/post-biyori-api
npm install
npm run types && npm run typecheck && npm test
npm run deploy

# Secrets（Cloudflare ダッシュボードの Settings → Variables and Secrets から登録しても OK）
npx wrangler secret put AES_KEY            # secrets/delivery_keys.json の aesKeyBase64
npx wrangler secret put ADMIN_HMAC_SECRET  # secrets/delivery_keys.json の adminHmacSecret
```

疎通確認：
```bash
curl -fsS https://post-biyori-api.yasuiyasuofactory.workers.dev/health
# -> {"ok":true,"service":"post-biyori-api","storage":"kv"}
```

4. 既存コンテンツを Workers KV へ一括投入：
```bash
python3 tools/publish_item.py --all
```

---

## Step 2. GitHub 公開前のセキュリティ確認

1. **秘密ファイルが `.gitignore` で除外されていること**：
   - `secrets/`（`delivery_keys.json`, `upload-keystore.jks`）
   - `android/key.properties`
   - `workers/post-biyori-api/.dev.vars`
   - `.agents/`
2. **クリーン公開ブランチ（`public-main`）の運用**：
   - ローカルの `public-main` ブランチから GitHub の `main` へ push します：
     ```bash
     git push origin public-main:main
     ```

---

## Step 3. GitHub Pages の有効化（自動デプロイ）

1. GitHub リポジトリの **Settings → Secrets and variables → Actions → Variables** タブで以下を登録（任意：未設定でもコードのデフォルト値で同じ Workers URL が使われます）：
   - Name: `REMOTE_CATALOG_URL`
   - Value: `https://post-biyori-api.yasuiyasuofactory.workers.dev`
2. **Settings → Pages → Build and deployment → Source** を **GitHub Actions** に変更。
3. `main` ブランチへ push（または Actions タブから **Deploy Post Biyori Web to GitHub Pages** を手動実行）すると自動ビルド＆公開されます：
   - アプリ URL：`https://yamatotakeru.github.io/post-biyori/`
   - プライバシーポリシー URL：`https://yamatotakeru.github.io/post-biyori/privacy-policy.html`

---

## ローカル確認コマンド

```bash
# ローカルブラウザで確認（PC 画面では自動でスマホ風フレーム表示）
flutter run -d chrome

# Android ビルド（デフォルトで公開 Workers KV API に接続）
flutter build appbundle --release
```
