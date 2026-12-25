/// Delivery configuration for remote catalog API (Cloudflare Workers or GAS).
///
/// Pass the deployed API URL at build time via `--dart-define`:
/// `flutter build web --release --dart-define=REMOTE_CATALOG_URL=https://post-biyori-api.example.workers.dev`
///
/// When left empty (default in open-source builds / tests), the app starts with
/// the bundled offline starter letters (`assets/bundled_catalog.json`).
const String kDefaultRemoteCatalogUrl = String.fromEnvironment(
  'REMOTE_CATALOG_URL',
  defaultValue: '',
);

/// Default timeout when fetching remote catalog data.
const Duration kCatalogFetchTimeout = Duration(seconds: 12);
