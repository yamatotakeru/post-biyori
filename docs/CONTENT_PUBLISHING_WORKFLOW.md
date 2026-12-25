# 📮 Cloudflare Workers KV 移行＆スマホ版 Antigravity 自動公開ガイド

Google Drive への書き込み権限を一切使わず、**Cloudflare Workers KV（無料枠・カード登録不要・Namespace 完全隔離）** へ 1 ネタ 1 キー追記型で即時公開する運用ガイドです。

---

## 1. 初回セットアップ（1 回だけ・約 2 分）

### ① Cloudflare Workers KV Namespace を作成
Cloudflare ダッシュボード（左メニュー **Storage & Databases → Workers KV → Create a namespace**）で名前 **`post-biyori-content`** を作成し、表示される **Namespace ID** をコピーします。

（※ API トークンに KV 権限を付けていれば CLI でも作成可能：`npx wrangler kv namespace create CONTENT_KV`）

### ② `wrangler.jsonc` に KV バインディングを追加
`workers/post-biyori-api/wrangler.jsonc` のコメントアウトを外し、コピーした ID を入れます：
```jsonc
  "kv_namespaces": [
    { "binding": "CONTENT_KV", "id": "<コピーしたNamespace ID>" }
  ],
```

### ③ 管理者投稿鍵を登録して Worker をデプロイ
```bash
cd workers/post-biyori-api
read -s "CLOUDFLARE_API_TOKEN?Token: " && echo "" && export CLOUDFLARE_API_TOKEN

# 型再生成・テスト・デプロイ
npm run types && npm run typecheck && npm test
npm run deploy

# 管理者投稿鍵を Cloudflare Secrets に登録（secrets/delivery_keys.json の adminHmacSecret を貼る）
npx wrangler secret put ADMIN_HMAC_SECRET

unset CLOUDFLARE_API_TOKEN
```
確認：
```bash
curl -fsS https://post-biyori-api.yasuiyasuofactory.workers.dev/health
# -> {"ok":true,"service":"post-biyori-api","storage":"kv"}
```

### ④ 既存ネタ（＋新ネタ）を Workers KV へ一括移行（1 コマンド！）
```bash
python3 tools/publish_item.py --all
```
これで `content/items/*` にある全ネタが AES-256-GCM 暗号化されて KV へ移行され、即時配信が開始されます！  
※ 移行が完了したら、以前の Google Apps Script のデプロイは停止・削除して問題ありません。

---

## 2. 日常の運用（スマホ版 Antigravity の Remote Control から）

1. スマホ版 Antigravity から普通に話しかける：
   > 「今日、雨の日にほっこりする猫の小話を作って」  
   > 「片手で遊べる縦画面のブロック崩しミニゲームを作って」
2. Antigravity が下書き・ゲームを作成して `python3 tools/publish_item.py <id> --dry-run` で検証・提示。
3. スマホから返信：
   > 「OK、公開して！」
4. Antigravity が `python3 tools/publish_item.py <id>` を自動実行 → 暗号化 → Workers KV 保存＋エッジキャッシュ即時パージ → **約 1 秒で「ポスト日和」に届きます！**

---

## 3. コマンドリファレンス

```bash
# ローカル暗号化・復号チェックのみ（アップロードしない）
python3 tools/publish_item.py 2026-12-25-b --dry-run

# 1 通を公開（または同名 ID を上書き更新）
python3 tools/publish_item.py 2026-12-25-b

# content/items/* の全ネタを一括移行・同期
python3 tools/publish_item.py --all

# 公開済みネタを即時取り下げ
python3 tools/publish_item.py 2026-12-25-b --delete
```
