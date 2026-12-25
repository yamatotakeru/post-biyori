import '../template/app_info_config.dart';

/// App-specific information for「ポスト日和」.
/// When creating a new app from this template, replace only this file and theme colors.
const AppInfoConfig kPostBiyoriInfo = AppInfoConfig(
  appName: 'ポスト日和',
  tagline: 'ネタで一時の安らぎを — AI が届ける小さなひとやすみ便',
  version: '1.0.0',
  iconEmoji: '📮',
  iconAssetPath: 'assets/branding/app_icon_512.png',
  conceptTitle: 'このアプリのコンセプト',
  conceptParagraphs: [
    '「AI を使って、人生をちょっと楽しくできる小さな体験を形にしてみたい」という個人的な思いから生まれた、広告なし・完全無料のひとやすみアプリです。',
    'SNS やニュースのタイムラインから少しだけ離れて、ポストに届いたほっこり小話、シュールな一言、不思議な短編、片手で遊べるミニゲームを、気が向いたときにのんびり楽しめます。',
  ],
  aiNotice:
      '※ 届くコンテンツはすべて、制作者がテーマやアイデアを考えて AI と一緒に生成・確認したうえで配信しています。',
  features: [
    AppFeatureItem(
      icon: '📬',
      title: 'ポストに届く日替わり・気まぐれ便',
      description: 'アプリを開くだけで新しいネタが届きます。ジャンルによって封筒の色や切手が変わります。',
    ),
    AppFeatureItem(
      icon: '🎮',
      title: '片手・縦画面で遊べるミニゲーム',
      description: '持ち替え不要の縦画面のまま、1分シューティングやシンプルな暇つぶしアクションで気軽に気分転換できます。',
    ),
    AppFeatureItem(
      icon: '⭐',
      title: 'たからばこ（端末に永続保存）',
      description: '気に入った手紙に「とっておく」スタンプを押すと端末内に丸ごと保存され、オフラインでもずっと見返せます。',
    ),
    AppFeatureItem(
      icon: '🎨',
      title: '3つのポップ配色＆広告なし',
      description: '広告や課金は一切ありません。右上の 🎨 から気分に合わせて配色テーマを切り替えられます。',
    ),
  ],
  credits: [
    AppCreditEntry(
      role: '企画・制作',
      name: 'MASASHI SASABUCHI',
      note: 'Yasui Yasuo Factory（個人開発 / make001）',
    ),
    AppCreditEntry(
      role: 'コンテンツ生成',
      name: 'AI アシスタント協業',
      note: 'テキスト・ミニゲーム・UI構成の試作',
    ),
    AppCreditEntry(
      role: 'サウンド・図形',
      name: 'プロシージャル生成',
      note: 'Canvas ベクター描画 / Web Audio API 合成音',
    ),
  ],
  libraries: [
    AppLibraryEntry(
      name: 'Flutter SDK',
      purpose: 'クロスプラットフォーム UI フレームワーク',
      license: 'BSD-3-Clause',
    ),
    AppLibraryEntry(
      name: 'webview_flutter',
      purpose: 'HTML5 ミニゲームのサンドボックス実行',
      license: 'BSD-3-Clause',
    ),
    AppLibraryEntry(
      name: 'flutter_animate',
      purpose: 'スタンプ・モーダルのポップアニメーション',
      license: 'MIT',
    ),
    AppLibraryEntry(
      name: 'confetti',
      purpose: '手紙開封・お気に入り保存時の紙吹雪演出',
      license: 'MIT',
    ),
    AppLibraryEntry(
      name: 'shared_preferences',
      purpose: 'たからばこ保存・テーマ設定の端末永続化',
      license: 'BSD-3-Clause',
    ),
    AppLibraryEntry(
      name: 'http / crypto / cryptography',
      purpose: '安全なカタログ同期・署名検証・復号処理',
      license: 'BSD / Apache-2.0',
    ),
  ],
  privacyPolicyUpdated: '2026年12月25日',
  privacyPolicySections: [
    AppPrivacySection(
      title: '1. 個人情報の収集について',
      body:
          '「ポスト日和」は、アカウント登録・ログインを不要としており、氏名・メールアドレス・位置情報・端末識別子などの個人情報を一切収集・送信しません。',
    ),
    AppPrivacySection(
      title: '2. 広告・アクセス解析について',
      body:
          '本アプリには広告配信 SDK、行動追跡ツール、クラッシュ解析などの第三者トラッキング SDK を一切組み込んでいません。',
    ),
    AppPrivacySection(
      title: '3. ネットワーク通信の用途',
      body:
          'インターネット通信は、配信サーバー（Google Apps Script / Google Drive）から最新の手紙カタログおよびミニゲームデータを取得する目的のみに使用します。通信時にユーザー個人を識別する情報は送信しません。',
    ),
    AppPrivacySection(
      title: '4. 端末内データの保存',
      body:
          'お気に入り（「たからばこ」）に保存した手紙、既読状態、選択した配色テーマ、ミニゲームのハイスコアはすべてご利用端末のローカルストレージ内にのみ保存されます。アプリをアンインストールすると端末内データは削除されます。',
    ),
    AppPrivacySection(
      title: '5. ミニゲーム（WebView）の安全性',
      body:
          'アプリ内のミニゲームはローカルのサンドボックス環境で動作し、外部 Web サイトへの自動遷移を制限しています。',
    ),
  ],
  footerNote: '© 2026 ポスト日和 — 広告なし・無料・一時の安らぎのために',
);
