/// Reusable app metadata & credit configuration template.
/// Copy `lib/template/` to new projects and customize only `lib/config/app_info.dart`.
class AppFeatureItem {
  const AppFeatureItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  final String icon;
  final String title;
  final String description;
}

class AppCreditEntry {
  const AppCreditEntry({
    required this.role,
    required this.name,
    this.note,
  });

  final String role;
  final String name;
  final String? note;
}

class AppLibraryEntry {
  const AppLibraryEntry({
    required this.name,
    required this.purpose,
    required this.license,
  });

  final String name;
  final String purpose;
  final String license;
}

class AppPrivacySection {
  const AppPrivacySection({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;
}

class AppInfoConfig {
  const AppInfoConfig({
    required this.appName,
    required this.tagline,
    required this.version,
    required this.iconEmoji,
    this.iconAssetPath,
    required this.conceptTitle,
    required this.conceptParagraphs,
    required this.features,
    required this.aiNotice,
    required this.credits,
    required this.libraries,
    this.privacyPolicyUpdated,
    this.privacyPolicySections = const [],
    this.footerNote,
  });

  final String appName;
  final String tagline;
  final String version;
  final String iconEmoji;
  final String? iconAssetPath;
  final String conceptTitle;
  final List<String> conceptParagraphs;
  final List<AppFeatureItem> features;
  final String aiNotice;
  final List<AppCreditEntry> credits;
  final List<AppLibraryEntry> libraries;
  final String? privacyPolicyUpdated;
  final List<AppPrivacySection> privacyPolicySections;
  final String? footerNote;
}
