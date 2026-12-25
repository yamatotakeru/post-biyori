import 'package:material_ui/material_ui.dart';

import '../theme/pop_theme.dart';
import 'app_info_config.dart';

/// Reusable "About / Concept / Credits / Open-Source Licenses" screen template.
/// Designed so future apps can reuse the exact layout and data structure while
/// swapping only [AppInfoConfig] and [PopThemeSpec].
class AppAboutScreen extends StatelessWidget {
  const AppAboutScreen({
    super.key,
    required this.config,
    required this.theme,
  });

  final AppInfoConfig config;
  final PopThemeSpec theme;

  @override
  Widget build(BuildContext context) {
    final t = theme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: t.backgroundGradient),
        child: SafeArea(
          child: Column(
            children: [
              // Top App Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.cardBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.border, width: 2),
                        ),
                        child: Icon(Icons.arrow_back, size: 18, color: t.ink),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'このアプリについて',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    // 1. Hero Card
                    _SectionCard(
                      theme: t,
                      backgroundColor: t.secondary.withValues(alpha: 0.45),
                      child: Column(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: t.cardBg,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: t.border,
                                width: t.borderWidth,
                              ),
                            ),
                            child: config.iconAssetPath != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(19),
                                    child: Image.asset(
                                      config.iconAssetPath!,
                                      width: 72,
                                      height: 72,
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : Text(
                                    config.iconEmoji,
                                    style: const TextStyle(fontSize: 34),
                                  ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            config.appName,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: t.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            config.tagline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: t.subInk,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: t.cardBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: t.border, width: 1.5),
                            ),
                            child: Text(
                              'Version ${config.version}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 2. Concept Section
                    _SectionCard(
                      theme: t,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeading(
                            icon: '💡',
                            title: config.conceptTitle,
                            theme: t,
                          ),
                          const SizedBox(height: 10),
                          for (final p in config.conceptParagraphs) ...[
                            Text(
                              p,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.7,
                                color: t.ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: t.bgMid,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: t.border.withValues(alpha: 0.5),
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              config.aiNotice,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.6,
                                fontWeight: FontWeight.w700,
                                color: t.subInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 3. Features / How to enjoy
                    _SectionCard(
                      theme: t,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeading(
                            icon: '✨',
                            title: 'あそびかた・特徴',
                            theme: t,
                          ),
                          const SizedBox(height: 12),
                          for (int i = 0; i < config.features.length; i++) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: t.secondary.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(11),
                                    border:
                                        Border.all(color: t.border, width: 1.5),
                                  ),
                                  child: Text(
                                    config.features[i].icon,
                                    style: const TextStyle(fontSize: 16),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        config.features[i].title,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: t.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        config.features[i].description,
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.5,
                                          color: t.subInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (i < config.features.length - 1)
                              const SizedBox(height: 12),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 4. Credits Section
                    _SectionCard(
                      theme: t,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeading(
                            icon: '🙌',
                            title: 'クレジット',
                            theme: t,
                          ),
                          const SizedBox(height: 10),
                          for (int i = 0; i < config.credits.length; i++) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 112,
                                  child: Text(
                                    config.credits[i].role,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: t.subInk,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        config.credits[i].name,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                          color: t.ink,
                                        ),
                                      ),
                                      if (config.credits[i].note != null)
                                        Text(
                                          config.credits[i].note!,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: t.subInk,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (i < config.credits.length - 1)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                child: Divider(
                                  height: 1,
                                  color: t.border.withValues(alpha: 0.15),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),

                    if (config.privacyPolicySections.isNotEmpty) ...[
                      const SizedBox(height: 14),

                      // 5. Privacy Policy Section
                      _SectionCard(
                        theme: t,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionHeading(
                              icon: '🔒',
                              title: 'プライバシーポリシー',
                              theme: t,
                            ),
                            if (config.privacyPolicyUpdated != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                '最終更新日：${config.privacyPolicyUpdated!}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: t.subInk,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            for (int i = 0;
                                i < config.privacyPolicySections.length;
                                i++) ...[
                              Text(
                                config.privacyPolicySections[i].title,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: t.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                config.privacyPolicySections[i].body,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.6,
                                  color: t.subInk,
                                ),
                              ),
                              if (i < config.privacyPolicySections.length - 1)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Divider(
                                    height: 1,
                                    color: t.border.withValues(alpha: 0.15),
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // 6. Libraries & Open-Source Licenses Section
                    _SectionCard(
                      theme: t,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SectionHeading(
                            icon: '📚',
                            title: '使用ライブラリ・ライセンス',
                            theme: t,
                          ),
                          const SizedBox(height: 10),
                          for (int i = 0; i < config.libraries.length; i++) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        config.libraries[i].name,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w900,
                                          color: t.ink,
                                        ),
                                      ),
                                      Text(
                                        config.libraries[i].purpose,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: t.subInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.bgMid,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: t.border.withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    config.libraries[i].license,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: t.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (i < config.libraries.length - 1)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                child: Divider(
                                  height: 1,
                                  color: t.border.withValues(alpha: 0.15),
                                ),
                              ),
                          ],
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: GestureDetector(
                              onTap: () {
                                showLicensePage(
                                  context: context,
                                  applicationName: config.appName,
                                  applicationVersion: config.version,
                                  applicationIcon: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: config.iconAssetPath != null
                                        ? ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            child: Image.asset(
                                              config.iconAssetPath!,
                                              width: 48,
                                              height: 48,
                                              fit: BoxFit.cover,
                                            ),
                                          )
                                        : Text(
                                            config.iconEmoji,
                                            style:
                                                const TextStyle(fontSize: 36),
                                          ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                  horizontal: 14,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: t.secondary,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: t.border, width: 2),
                                ),
                                child: Text(
                                  '📜 オープンソースライセンス全文を見る',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: t.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (config.footerNote != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        config.footerNote!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: t.subInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.theme,
    required this.child,
    this.backgroundColor,
  });

  final PopThemeSpec theme;
  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor ?? theme.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.border, width: theme.borderWidth),
        boxShadow: theme.cardShadow,
      ),
      child: child,
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.theme,
  });

  final String icon;
  final String title;
  final PopThemeSpec theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w900,
            color: theme.ink,
          ),
        ),
      ],
    );
  }
}
