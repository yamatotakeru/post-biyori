# 📮 コンテンツ制作ガイド（クラウド Remote Agent / 制作者向け）

このフォルダ（`content/items/<id>/`）に新しい手紙を追加して `main` ブランチへ push すると、GitHub Actions（`.github/workflows/publish-content.yml`）が自動で AES-256-GCM 暗号化して **Cloudflare Workers KV** へ即時公開します（Mac がスリープ／電源オフでも動作します）。

フォルダを削除して `main` へ push すると、KV からも自動で取り下げられます。

---

## フォルダ構成
- 通常の手紙（`story` / `visual`）：`content/items/YYYY-MM-DD/letter.json`
- HTML5 ミニゲーム（`interactive`）：`content/items/YYYY-MM-DD/letter.json` ＋ `game.html`
- 同日に複数追加する場合の ID 例：`2026-12-26-b`（フォルダ名と `letter.json` 内の `"id"` を完全一致させる）

---

## `letter.json` 必須フィールド

```json
{
  "id": "2026-12-26",
  "date": "2026-12-26",
  "displayDate": "12月26日",
  "genre": "ほっこり",
  "type": "story",
  "title": "タイトル",
  "subtitle": "ひとこと説明",
  "envelopeColor": "#FFE3EC",
  "envelopeFlapColor": "#FFC2D6",
  "stampColor": "#FF85A1",
  "stampIcon": "🌸",
  "paperColor": "#FFFDF7",
  "body": [
    "本文1段落目",
    "本文2段落目"
  ],
  "ps": "追伸（任意）"
}
```

### 種別ごとのオプション
- **`genre`**：`"ほっこり"` / `"シュール"` / `"ふしぎ"` / `"ミニゲーム"`
- **`type`**：
  - `"story"`：`body`（文字列配列）＋ 任意 `illustrationKey`（`"nikuman"`, `"penguin"`, `"vending"` 等）
  - `"visual"`：`caption`（文字列）＋ 任意 `illustrationKey` または `imageUrl`
  - `"interactive"`：`htmlFile: "game.html"`、`gameMode: "fullscreen"`（推奨）または `"inline"`、`gameHeight`（inline 時デフォルト `320`）

### HTML5 ミニゲーム（`game.html`）制作ルール
1. **1 ファイル完結**（外部 CDN・外部画像・外部フォント読み込み禁止）
2. **縦画面・片手操作** 前提（`pointerdown` / `pointermove` / `pointerup` を使用すれば Web の PC マウス＆WASD/Space ブリッジにも自動対応）
3. **`localStorage` は必ず `try { ... } catch (_) {}` で保護**（Web の完全隔離 `sandbox="allow-scripts"` でも止まらないようにする）
4. サウンドは Web Audio API のプロシージャル合成音を使用（初回ユーザー操作後に鳴らす）
