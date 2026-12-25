/// Delivery configuration for remote catalog API (Cloudflare Workers KV).
///
/// Defaults to the public read-only Cloudflare Worker endpoint (contains zero
/// secrets — all decryption and signing stay server-side). You can still override
/// it at build time via `--dart-define=REMOTE_CATALOG_URL=...`.
const String kDefaultRemoteCatalogUrl = String.fromEnvironment(
  'REMOTE_CATALOG_URL',
  defaultValue: 'https://post-biyori-api.yasuiyasuofactory.workers.dev',
);

/// Default timeout when fetching remote catalog data.
const Duration kCatalogFetchTimeout = Duration(seconds: 12);
