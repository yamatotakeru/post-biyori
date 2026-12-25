# 🚀 Google Play ストア公開・リリース準備チェックリスト（ポスト日和）

パッケージ名：`com.yasuiyasuofactory.post_biyori`  
正式アプリ名：`ポスト日和`

---

## 1. リポジトリ内で完了済みの準備
- [x] **正式アプリ名統一**：Android (`AndroidManifest.xml`) / iOS (`Info.plist`) / アプリ内タイトル・About 画面すべて `ポスト日和` に統一
- [x] **パッケージ名設定**：`com.yasuiyasuofactory.post_biyori`（`build.gradle.kts`・`MainActivity.kt`）
- [x] **完全オリジナル アプリアイコン生成**（外部素材・絵文字フォント不使用、自前 Canvas ベクター生成）
  - Play Store 提出用（512×512px）：`assets/branding/app_icon_512.png`
  - 高解像度マスター（1024×1024px）：`assets/branding/app_icon_1024.png`
  - Android レガシー（`mipmap-mdpi`〜`xxxhdpi`）＋ Adaptive Icon（`mipmap-anydpi-v26` + foreground / background / monochrome）
  - iOS `AppIcon.appiconset` 全サイズ
- [x] **Play Store フィーチャーグラフィック（1024×500px）**：`assets/branding/feature_graphic_1024x500.png`
- [x] **スプラッシュ画面設定**：Android 11 以下（`launch_background.xml`）＆ Android 12+（`values-v31/styles.xml`、`values-night-v31/styles.xml`）
- [x] **Android リリース署名設定**：
  - Upload Keystore：`secrets/upload-keystore.jks`（`.gitignore` 除外済み）
  - 署名設定：`android/key.properties`（`.gitignore` 除外済み）
  - `android/app/build.gradle.kts`：release ビルド時に自動署名＋R8 縮小（`isMinifyEnabled` / `isShrinkResources`）
- [x] **プライバシーポリシー整備**：
  - アプリ内表示：「このアプリについて」画面に組み込み済み
  - ドキュメント：`docs/PRIVACY_POLICY.md`
  - 公開用静的 HTML：`docs/privacy-policy.html`
- [x] **本番配信＆二重セキュリティ疎通確認済み**：`python3 tools/verify_delivery.py` にて GAS 直叩き拒否（`unauthorized`）、HMAC 署名付き取得、AES-256-GCM 復号（`catalog.json` 6通＋分割ミニゲーム 3件）すべて通過済み

---

## 2. 公開前に必須で実施すること（オーナー作業）

### ① 署名鍵のバックアップ（最重要！）
> ⚠️ **紛失すると二度とアプリをアップデートできなくなります。**
- 以下の 2 ファイルを、Git 以外の安全な保管場所（パスワードマネージャ、暗号化 USB、非公開クラウド等）へ必ずバックアップしてください：
  1. `secrets/upload-keystore.jks`
  2. `android/key.properties`
  3. （あわせて配信暗号化鍵）`secrets/delivery_keys.json`

### ② Google Drive / Apps Script の本番セキュリティ反映（✅ 疎通確認済み）
- 2026-12-25 時点で `python3 tools/verify_delivery.py` により、直叩き拒否（`{"error":"unauthorized"}`）・HMAC 署名検証・AES-256-GCM 復号（`catalog.json`＋分割パッケージ 3 件）すべて `ALL CHECKS PASSED` を確認済みです。
- 今後コンテンツを追加・差し替えした際も `python3 tools/verify_delivery.py` で一発確認できます。

### ③ プライバシーポリシー URL の公開
- `docs/privacy-policy.html` の連絡先メール欄を必要に応じて更新し、Web 上に公開（例：GitHub Pages、Google Sites、Cloudflare Pages 等・無料）。
- 公開した HTTPS URL を Google Play Console の「アプリのコンテンツ → プライバシー ポリシー」へ登録します。

### ④ スクリーンショット撮影（スマホ縦画面）
- Google Play 提出要件：スマートフォン用スクリーンショット **最低 2 枚（推奨 4〜6 枚）**、縦横比 16:9（例：1080×1920px 等の PNG/JPEG）。
- おすすめ撮影カット：
  1. ポスト画面（新着あり・サニーポップ）
  2. 手紙開封画面（小話またはイラスト）
  3. 縦画面ミニゲーム（1分シューティング／てくてくラン）
  4. 「たからばこ（お気に入り）」または 3 テーマ切替シート

---

## 3. Google Play Console 入力用テンプレート

### 基本情報
- **アプリ名（30文字以内）**：`ポスト日和`
- **簡単な説明（80文字以内・案）**：
  > 広告なし・無料。ポストに届くほっこり小話や片手ミニゲームで、ほっと一息つける小さなひとやすみアプリ。
- **詳しい説明（4000文字以内・案）**：
  > 📮 **ポストに届く、小さなひとやすみ便「ポスト日和」**
  >
  > SNS やニュースのタイムラインから少しだけ離れて、ふっと笑えたり心がゆるんだりする「一時の安らぎ」をお届けする、広告なし・完全無料のアプリです。
  >
  > **【こんな楽しみ方ができます】**
  > ・📬 **気まぐれに届く手紙**：ほっこり小話、シュールな一言、ふしぎな短編など、開くだけで新しいネタが届きます。
  > ・🎮 **片手・縦画面で遊べるミニゲーム**：持ち替え不要の縦画面のまま、1分シューティングやシンプルな暇つぶしアクションで気軽にリフレッシュ！
  > ・⭐ **たからばこ（オフライン保存）**：気に入った手紙に「とっておく」スタンプを押すと端末内に丸ごと保存され、オフラインでもいつでも見返せます。
  > ・🎨 **3つのポップ配色**：サニーポップ／パステルピクニック／トイボックスから気分に合わせて着せ替え可能。
  >
  > **【安心して使えます】**
  > ・広告なし・課金なし・アカウント登録不要
  > ・個人情報の収集やアクセス解析トラッキングは一切行っていません
  >
  > ※ 届くコンテンツはすべて、制作者がテーマやアイデアを考えて AI と一緒に生成・確認したうえで配信しています。

- **カテゴリ**：`エンターテインメント`（または `ライフスタイル`）
- **無料 / 有料**：無料

### 「アプリのコンテンツ」回答ガイド
| 項目 | 回答内容 |
|---|---|
| プライバシー ポリシー | 公開した `privacy-policy.html` の URL |
| 広告 | **いいえ、アプリには広告は含まれません** |
| アプリへのアクセス権限 | **すべての機能が制限なく利用可能**（ログイン不要） |
| コンテンツのレーティング | 質問票に回答（暴力・性的・賭博・ユーザー間チャット等すべて「いいえ」→ 全年齢対象相当） |
| ターゲット ユーザー | 個人開発の一般向けアプリ（13歳以上、または全年齢※13歳未満を含める場合はファミリーポリシー確認が必要。迷う場合は **13歳以上** にすると審査がスムーズ） |
| ニュースアプリ | いいえ |
| 政府アプリ / 金融機能 / 健康機能 | いいえ |
| データ セーフティ | **「ユーザーデータを収集または共有していますか？」→ いいえ**（アカウントなし・広告/解析SDKなし・保存は端末ローカルのみ） |
| AI 生成コンテンツに関する宣言 | 該当項目があれば「制作者が事前生成・確認済みの静的コンテンツを配信（ユーザー入力によるリアルタイム AI 生成チャット機能はなし）」として回答 |

---

## 4. リリース用 AAB ビルド＆バージョン更新手順

### ビルドコマンド
```bash
# 1. 静的解析＆テスト確認
flutter analyze
flutter test

# 2. 署名済み Android App Bundle (.aab) をビルド
flutter build appbundle --release
# ※ macOS 環境で font-subset が exit code -9 で止まる場合は以下を使用:
flutter build appbundle --release --no-tree-shake-icons
# ※ Android Studio の SDK Manager で「Android SDK Command-line Tools」を入れ
#    `flutter doctor --android-licenses` を完了しておくとツールチェーン警告が解消されます。
```
生成先：`build/app/outputs/bundle/release/app-release.aab`

### アップデート時のバージョン上げ方
`pubspec.yaml` の `version: 1.0.0+1` を更新します：
- `1.0.0` → 表示バージョン（`versionName`）
- `+1` → 内部バージョン番号（`versionCode`：ストアへ再アップロードするたびに **必ず 1 ずつ増やす**）
