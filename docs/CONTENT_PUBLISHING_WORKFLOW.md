# 📮 スマホ版 Antigravity からのネタ自動生成＆ワンコマンド公開ガイド

`catalog.json` を毎回上書きせず、**1 ネタ ＝ `packages/<id>.json` の 1 ファイル追記** で自動配信できる運用ガイドです。

---

## 1. 初回セットアップ（1 回だけ・約 3 分）

### ① 管理者投稿鍵（`adminHmacSecret`）を生成
既存の読み取り鍵・AES 鍵は一切変更せず、書き込み専用の `adminHmacSecret` だけを追加します：
```bash
python3 tools/init_secrets.py
```
あわせて、手元の `secrets/delivery_keys.json` に本番の GAS URL も控えておくと `--url` 指定なしで投稿できます（`secrets/` は `.gitignore` 除外済み）：
```json
{
  "aesKeyBase64": "...",
  "hmacSecret": "...",
  "adminHmacSecret": "...",
  "gasUrl": "https://script.google.com/macros/s/.../exec"
}
```

### ② Google Apps Script を最新コードへ更新
1. https://script.google.com/ で既存のプロジェクトを開く。
2. **プロジェクトの設定（歯車）→ スクリプト プロパティ** に以下 3 つが揃っていることを確認・追加：
   - `DRIVE_FOLDER_ID`：配信用 Drive フォルダ ID
   - `HMAC_SECRET`：`secrets/delivery_keys.json` の `hmacSecret`
   - `ADMIN_HMAC_SECRET`：`secrets/delivery_keys.json` の `adminHmacSecret`（**新規追加！**）
3. エディタに最新の `tools/gas_drive_relay.gs` を貼り付けて保存。
4. 右上 **「デプロイ」→「デプロイを管理」→ 鉛筆アイコン →「新バージョン」→「デプロイ」**（既存 URL は維持されます）。

### ③ Cloudflare Worker を再デプロイ（v2 追記パッケージの並列復号マージを反映）
```bash
cd workers/post-biyori-api
read -s "CLOUDFLARE_API_TOKEN?Token: " && echo "" && export CLOUDFLARE_API_TOKEN
npm run deploy
unset CLOUDFLARE_API_TOKEN
```
※ すでに登録済みの Secrets（`GAS_URL` / `HMAC_SECRET` / `AES_KEY`）はそのまま維持されます。

---

## 2. 日常の運用（スマホ版 Antigravity の Remote Control から）

家の Mac の Antigravity とスマホ版 Antigravity をペアリングしておけば、外出先やソファの上からチャットするだけで完結します：

1. スマホ版 Antigravity で普通に話しかける：
   > 「今日、雨の日にほっこりする猫の小話を作って」  
   > 「片手で遊べる縦画面のブロック崩しミニゲームを作って」
2. Antigravity が下書き・コードを作成して `python3 tools/publish_item.py <id> --dry-run` で検証・提示。
3. 内容を見てスマホから返信：
   > 「OK、公開して！」
4. Antigravity が `python3 tools/publish_item.py <id>` を自動実行 → AES-256-GCM で 2 段暗号化（`meta` + `payload`）→ 管理者署名付き POST で Google Drive の `packages/<id>.json` へ自動追加！
5. 最大 5 分以内に Cloudflare Workers 経由で「ポスト日和」（ブラウザ版・アプリ版）に新着として届きます！

---

## 3. コマンドリファレンス

```bash
# 暗号化・復号セルフチェックのみ（Drive へは送らない）
python3 tools/publish_item.py 2026-12-26 --dry-run

# Google Drive の packages/2026-12-26.json へ新規公開（または同名更新）
python3 tools/publish_item.py 2026-12-26

# 公開済みネタを取り下げ（Drive 上の packages/2026-12-26.json をゴミ箱へ移動）
python3 tools/publish_item.py 2026-12-26 --delete
```
