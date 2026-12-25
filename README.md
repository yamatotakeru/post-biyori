# 📮 ぽすと日和（仮）

**「ネタで一時の安らぎを」** をコンセプトにした、AI生成コンテンツが届く Android / Flutter アプリです。  
サーバーを持たず、Google Drive に `catalog.json` を置くだけで新しい手紙（小話・イラスト・HTMLミニゲーム）を配信できます。

## 主な機能
- **ポスト開封体験**：新着が届くとポストの旗が上がり、封筒が揺れて開封時に紙吹雪が舞います。
- **3種類のポップ配色テーマ**（アプリ右上の 🎨 からいつでも切替）：サニーポップ（初期）／パステルピクニック／トイボックス
- **3つのコンテンツ型**：`story`（小話＋挿絵）、`visual`（イラスト・2コマ）、`interactive`（1ファイルHTMLミニゲームをサンドボックスWebViewで実行）
- **たからばこ（お気に入り永続保存）**：★を押した手紙は本文・ミニゲームごと端末ローカルに保存され、完全オフラインで見返せます。
- **サーバー不要の Google Drive 配信**：詳細は [docs/DRIVE_SETUP.md](docs/DRIVE_SETUP.md) を参照してください。

## 開発・実行コマンド
```bash
# コンテンツ（content/items/*）から catalog.json を生成
python3 tools/build_catalog.py

# 依存取得・静的解析・テスト
flutter pub get
flutter analyze
flutter test

# Android 実機・エミュレータで起動
flutter run

# Android リリース用 APK / App Bundle ビルド
flutter build apk --release
flutter build appbundle --release
```
