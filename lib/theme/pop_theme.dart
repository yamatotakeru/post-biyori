import 'package:material_ui/material_ui.dart';

enum PopThemeId {
  sunny,
  pastel,
  toy;

  static PopThemeId fromName(String? name) {
    for (final value in PopThemeId.values) {
      if (value.name == name) return value;
    }
    return PopThemeId.sunny;
  }
}

class PopThemeSpec {
  const PopThemeSpec({
    required this.id,
    required this.name,
    required this.description,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.ink,
    required this.subInk,
    required this.primary,
    required this.primaryText,
    required this.secondary,
    required this.accent,
    required this.cardBg,
    required this.navBg,
    required this.border,
    required this.borderWidth,
    required this.hardShadow,
    required this.postBody,
    required this.postPole,
    required this.hill1,
    required this.hill2,
    required this.swatches,
  });

  final PopThemeId id;
  final String name;
  final String description;
  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;
  final Color ink;
  final Color subInk;
  final Color primary;
  final Color primaryText;
  final Color secondary;
  final Color accent;
  final Color cardBg;
  final Color navBg;
  final Color border;
  final double borderWidth;
  final bool hardShadow;
  final Color postBody;
  final Color postPole;
  final Color hill1;
  final Color hill2;
  final List<Color> swatches;

  LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.58, 1.0],
        colors: [bgTop, bgMid, bgBottom],
      );

  List<BoxShadow> get cardShadow => hardShadow
      ? [
          BoxShadow(
            color: border,
            offset: const Offset(0, 3.5),
            blurRadius: 0,
          ),
        ]
      : [
          BoxShadow(
            color: primary.withValues(alpha: 0.2),
            offset: const Offset(0, 6),
            blurRadius: 14,
          ),
        ];

  List<BoxShadow> get buttonShadow => hardShadow
      ? [
          BoxShadow(
            color: border,
            offset: const Offset(0, 4),
            blurRadius: 0,
          ),
        ]
      : [
          BoxShadow(
            color: primary.withValues(alpha: 0.28),
            offset: const Offset(0, 6),
            blurRadius: 16,
          ),
        ];

  ThemeData toMaterialTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: secondary,
        surface: cardBg,
      ),
      scaffoldBackgroundColor: bgMid,
      fontFamilyFallback: const [
        'Hiragino Maru Gothic ProN',
        'Rounded Mplus 1c',
        'Noto Sans JP',
        'sans-serif',
      ],
    );
  }
}

const Map<PopThemeId, PopThemeSpec> kPopThemes = {
  PopThemeId.sunny: PopThemeSpec(
    id: PopThemeId.sunny,
    name: 'サニーポップ',
    description: '王道の明るく元気なクリーム＆コーラル',
    bgTop: Color(0xFFE8F7FF),
    bgMid: Color(0xFFFFF8EC),
    bgBottom: Color(0xFFFFEED6),
    ink: Color(0xFF2D2638),
    subInk: Color(0xFF6B6078),
    primary: Color(0xFFFF6B57),
    primaryText: Color(0xFFFFFFFF),
    secondary: Color(0xFFFFD95A),
    accent: Color(0xFF4CC9B0),
    cardBg: Color(0xFFFFFFFF),
    navBg: Color(0xFFFFFFFF),
    border: Color(0xFF2D2638),
    borderWidth: 2.5,
    hardShadow: true,
    postBody: Color(0xFFFF6B57),
    postPole: Color(0xFF5B6275),
    hill1: Color(0xFFA8E6CF),
    hill2: Color(0xFF7FD8BE),
    swatches: [
      Color(0xFFFFF8EC),
      Color(0xFFFF6B57),
      Color(0xFFFFD95A),
      Color(0xFF4CC9B0),
    ],
  ),
  PopThemeId.pastel: PopThemeSpec(
    id: PopThemeId.pastel,
    name: 'パステルピクニック',
    description: 'やさしい色合い＆ふんわり癒やしポップ',
    bgTop: Color(0xFFEAF6FF),
    bgMid: Color(0xFFFFF5F8),
    bgBottom: Color(0xFFF4EEFF),
    ink: Color(0xFF3C324A),
    subInk: Color(0xFF7B6D8E),
    primary: Color(0xFFFF85A1),
    primaryText: Color(0xFFFFFFFF),
    secondary: Color(0xFFFFE28A),
    accent: Color(0xFF80D8FF),
    cardBg: Color(0xFFFFFFFF),
    navBg: Color(0xFFFFFFFF),
    border: Color(0xFFE9C5D3),
    borderWidth: 2.0,
    hardShadow: false,
    postBody: Color(0xFFFF85A1),
    postPole: Color(0xFF9B8FB0),
    hill1: Color(0xFFC5F2DD),
    hill2: Color(0xFFB5E8FA),
    swatches: [
      Color(0xFFFFF5F8),
      Color(0xFFFF85A1),
      Color(0xFFFFE28A),
      Color(0xFF80D8FF),
    ],
  ),
  PopThemeId.toy: PopThemeSpec(
    id: PopThemeId.toy,
    name: 'トイボックス',
    description: 'くっきり太線＆おもちゃ箱風ビビッドポップ',
    bgTop: Color(0xFFB8F2FF),
    bgMid: Color(0xFFFFFDF0),
    bgBottom: Color(0xFFFFF1A8),
    ink: Color(0xFF1E1B2E),
    subInk: Color(0xFF54506B),
    primary: Color(0xFFFF8A00),
    primaryText: Color(0xFF1E1B2E),
    secondary: Color(0xFF00D2B8),
    accent: Color(0xFFFF4F8B),
    cardBg: Color(0xFFFFFFFF),
    navBg: Color(0xFFFFE95C),
    border: Color(0xFF1E1B2E),
    borderWidth: 3.0,
    hardShadow: true,
    postBody: Color(0xFFFF4F8B),
    postPole: Color(0xFF335CFF),
    hill1: Color(0xFF7CE868),
    hill2: Color(0xFF00D2B8),
    swatches: [
      Color(0xFFFFE95C),
      Color(0xFFFF4F8B),
      Color(0xFF00D2B8),
      Color(0xFF335CFF),
    ],
  ),
};
