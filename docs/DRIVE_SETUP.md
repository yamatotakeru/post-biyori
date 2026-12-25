# Google Drive 配信＆セキュリティ設定ガイド（旧構成アーカイブ）

> [!NOTE]
> 現在の配信ストレージは **Cloudflare Workers KV** へ移行済みです（Google Drive への権限は不要）。現行の運用手順は [CONTENT_PUBLISHING_WORKFLOW.md](./CONTENT_PUBLISHING_WORKFLOW.md) および [ARCHITECTURE_AND_WORKFLOW.md](./ARCHITECTURE_AND_WORKFLOW.md) を参照してください。  
> 以下は初期プロトタイプ時の Google Drive＋Apps Script 配信構成の記録です。

「ぽすと日和」は **Google Drive（`Public/app-sp/make001`）を正（マスター）** として配信し、次の二重ガードでコンテンツを保護します。

1. **アクセス保護（GAS 側）**：アプリが毎回 `現在時刻(ts)` と `HMAC-SHA256 署名(sig)` を付けてアクセスし、GAS 側で **±10分以内＆署名一致** を検証（ブラウザ直叩きや期限切れURLの使い回しを拒否）。
2. **ファイル暗号化（Drive 側）**：`catalog.json` と `packages/*.json` を **AES-256-GCM で暗号化** して配置（Drive 上のファイルを直接見られても中身は読めない）。

※ `secrets/` および `lib/config/delivery_secrets.dart` は `.gitignore` 済みで git に含まれません。

---

## 1. 初回セキュリティ反映手順（2分）

### ① Apps Script へ秘密鍵を登録＆コード更新（URL は変わりません）
1. https://script.google.com/ で既存プロジェクトを開きます。
2. 左メニューの **「プロジェクトの設定（歯車アイコン）」→「スクリプト プロパティ」→「スクリプト プロパティを追加」** を押します。
   - プロパティ：**`HMAC_SECRET`**
   - 値：手元の `secrets/delivery_keys.json` にある **`hmacSecret`** の文字列を貼り付けて保存。
3. エディタ画面に戻り、[gas_drive_relay.gs](../tools/gas_drive_relay.gs) の最新コードを貼り付けて保存。
4. 右上 **「デプロイ」→「デプロイを管理」→ 鉛筆アイコン（編集）→ バージョン「新バージョン」→「デプロイ」** を押します（既存の URL がそのまま維持されます）。

### ② 暗号化された `catalog.json` と `packages/` を Drive にアップロード
1. `make001/catalog.json` に、暗号化済みの `content/catalog.json` を上書きアップロード。
2. `make001/packages/` に、暗号化済みの `content/packages/*.json` を上書きアップロード。
3. 確認としてブラウザで GAS の URL を直接開いて **`{"error":"unauthorized"}`** と表示されれば、外部からの直叩き拒否が正常に効いています！

---

## 2. 日々の更新コマンド
```bash
# ミニゲームだけ個別DLに分離＋AES-256-GCM暗号化（おすすめ）
python3 tools/build_catalog.py --split-games

# 全手紙を1ファイルにまとめてAES-256-GCM暗号化
python3 tools/build_catalog.py

# （デバッグ用）暗号化なしで平文出力したい場合
python3 tools/build_catalog.py --split-games --no-encrypt

# 秘密鍵を再生成したい場合（変更後はアプリ再ビルド＋GASのHMAC_SECRET更新＋catalog再生成が必要）
python3 tools/init_secrets.py --force
```
