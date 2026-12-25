import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/delivery_config.dart';
import '../models/letter.dart';
import '../theme/pop_theme.dart';
import 'delivery_crypto.dart';

class SyncResult {
  const SyncResult({
    required this.success,
    required this.message,
    required this.letters,
  });

  final bool success;
  final String message;
  final List<Letter> letters;
}

class ItemFetchResult {
  const ItemFetchResult({
    required this.success,
    required this.letter,
    this.message,
  });

  final bool success;
  final Letter letter;
  final String? message;
}

/// Manages Google Drive / remote catalog sync (authoritative once synced),
/// on-demand individual letter package downloads, bundled offline fallback,
/// read markers, pop theme preference, and permanent offline favorites ("たからばこ").
class LetterRepository {
  LetterRepository({
    SharedPreferences? prefs,
    http.Client? httpClient,
    AssetBundle? assetBundle,
    DeliveryCrypto? crypto,
  })  : _httpClient = httpClient ?? http.Client(),
        _assetBundle = assetBundle ?? rootBundle,
        _crypto = crypto ?? DeliveryCrypto() {
    if (prefs != null) {
      _prefsFuture = Future.value(prefs);
    }
  }

  static const _keyTheme = 'post_biyori_theme';
  static const _keyReadIds = 'post_biyori_read_ids';
  static const _keySavedLettersMap = 'post_biyori_saved_letters_json';
  static const _keyDownloadedItemsMap = 'post_biyori_downloaded_items_json';
  static const _keyCachedCatalog = 'post_biyori_cached_catalog_json';
  static const _keyRemoteUrl = 'post_biyori_remote_url';

  Future<SharedPreferences>? _prefsFuture;
  final http.Client _httpClient;
  final AssetBundle _assetBundle;
  final DeliveryCrypto _crypto;

  Future<SharedPreferences> _getPrefs() {
    return _prefsFuture ??= SharedPreferences.getInstance();
  }

  Future<PopThemeId> loadTheme() async {
    final prefs = await _getPrefs();
    return PopThemeId.fromName(prefs.getString(_keyTheme));
  }

  Future<void> saveTheme(PopThemeId themeId) async {
    final prefs = await _getPrefs();
    await prefs.setString(_keyTheme, themeId.name);
  }

  Future<String> loadRemoteUrl() async {
    final prefs = await _getPrefs();
    final stored = prefs.getString(_keyRemoteUrl)?.trim() ?? '';
    // Automatically migrate legacy GAS URLs saved in older app installs
    if (stored.isNotEmpty &&
        !stored.contains('script.google.com/macros/s/')) {
      return stored;
    }
    return kDefaultRemoteCatalogUrl;
  }

  Future<void> saveRemoteUrl(String url) async {
    final prefs = await _getPrefs();
    await prefs.setString(_keyRemoteUrl, url.trim());
  }

  Future<Set<String>> loadReadIds() async {
    final prefs = await _getPrefs();
    return (prefs.getStringList(_keyReadIds) ?? const <String>[]).toSet();
  }

  Future<void> saveReadIds(Set<String> ids) async {
    final prefs = await _getPrefs();
    await prefs.setStringList(_keyReadIds, ids.toList());
  }

  /// Loads permanently saved offline favorite letters ("たからばこ").
  /// Favorites are stored independently from the active Drive catalog so rotating
  /// or replacing `catalog.json` never deletes what the user chose to keep.
  Future<Map<String, Letter>> loadSavedFavorites() async {
    final prefs = await _getPrefs();
    return _decodeLetterMap(prefs.getString(_keySavedLettersMap));
  }

  Future<void> saveFavoritesMap(Map<String, Letter> favorites) async {
    final prefs = await _getPrefs();
    await prefs.setString(_keySavedLettersMap, _encodeLetterMap(favorites));
  }

  Future<Map<String, Letter>> _loadDownloadedItems() async {
    final prefs = await _getPrefs();
    return _decodeLetterMap(prefs.getString(_keyDownloadedItemsMap));
  }

  Future<void> _saveDownloadedItem(Letter letter) async {
    final prefs = await _getPrefs();
    final map = await _loadDownloadedItems();
    map[letter.id] = letter;
    await prefs.setString(_keyDownloadedItemsMap, _encodeLetterMap(map));
  }

  Map<String, Letter> _decodeLetterMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      final result = <String, Letter>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map<String, dynamic>) {
          result[entry.key] = Letter.fromJson(entry.value as Map<String, dynamic>);
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  String _encodeLetterMap(Map<String, Letter> map) {
    return jsonEncode(map.map((key, value) => MapEntry(key, value.toJson())));
  }

  /// Loads the active feed letters:
  /// - If a remote Drive catalog has been synced at least once, uses ONLY that
  ///   remote catalog as the single source of truth (never merged with bundled samples).
  /// - Otherwise falls back to `assets/bundled_catalog.json` for first-launch offline UX.
  /// Any previously downloaded individual packages are hydrated automatically.
  Future<List<Letter>> loadLocalLetters() async {
    final prefs = await _getPrefs();
    List<Letter>? sourceLetters;

    // 1. Authoritative cached remote catalog (if synced at least once)
    final cachedRaw = prefs.getString(_keyCachedCatalog);
    if (cachedRaw != null && cachedRaw.isNotEmpty) {
      try {
        final catalog = LetterCatalog.fromJson(
          jsonDecode(cachedRaw) as Map<String, dynamic>,
        );
        sourceLetters = catalog.letters;
      } catch (_) {}
    }

    // 2. Fallback to bundled starter letters ONLY before first successful remote sync
    if (sourceLetters == null) {
      try {
        final bundledRaw =
            await _assetBundle.loadString('assets/bundled_catalog.json');
        final catalog = LetterCatalog.fromJson(
          jsonDecode(bundledRaw) as Map<String, dynamic>,
        );
        sourceLetters = catalog.letters;
      } catch (_) {
        sourceLetters = const [];
      }
    }

    // 3. Hydrate any summary-only entries that were already downloaded or favorited locally
    final downloaded = await _loadDownloadedItems();
    final favorites = await loadSavedFavorites();

    final hydrated = sourceLetters.map((letter) {
      if (!letter.needsDownload) return letter;
      final cached = downloaded[letter.id] ?? favorites[letter.id];
      if (cached != null && !cached.needsDownload) {
        return cached;
      }
      return letter;
    }).toList();

    hydrated.sort((a, b) => '${b.date}_${b.id}'.compareTo('${a.date}_${a.id}'));
    return hydrated;
  }

  /// Syncs remote catalog JSON from Google Drive (via GAS Web App) or any static host.
  /// On success, the remote catalog completely replaces the active feed list.
  Future<SyncResult> syncRemoteCatalog({String? overrideUrl}) async {
    final url = (overrideUrl ?? await loadRemoteUrl()).trim();
    final current = await loadLocalLetters();

    if (url.isEmpty) {
      return SyncResult(
        success: false,
        message: 'オフライン便を表示しています',
        letters: current,
      );
    }

    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      return SyncResult(
        success: false,
        message: 'URLの形式を確認してください',
        letters: current,
      );
    }

    try {
      final signedUri = _crypto.signRequest(uri, action: 'catalog');
      final response = await _httpClient
          .get(signedUri)
          .timeout(kCatalogFetchTimeout);
      if (response.statusCode != 200) {
        return SyncResult(
          success: false,
          message: '通信エラー (HTTP ${response.statusCode})',
          letters: current,
        );
      }

      final rawDecoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (rawDecoded is! Map<String, dynamic>) {
        return SyncResult(
          success: false,
          message: 'catalog.json の形式が正しくありません',
          letters: current,
        );
      }
      if (rawDecoded['error'] != null) {
        return SyncResult(
          success: false,
          message: rawDecoded['error'] == 'unauthorized'
              ? '認証エラー（署名または端末時刻を確認してください）'
              : '配信エラー: ${rawDecoded['error']}',
          letters: current,
        );
      }

      final decoded = await _crypto.decodeEnvelope(rawDecoded);
      if (decoded['letters'] is! List) {
        return SyncResult(
          success: false,
          message: 'catalog.json の形式が正しくありません',
          letters: current,
        );
      }

      final catalog = LetterCatalog.fromJson(decoded);
      final prefs = await _getPrefs();
      await prefs.setString(_keyCachedCatalog, jsonEncode(decoded));

      final refreshed = await loadLocalLetters();
      return SyncResult(
        success: true,
        message: '最新のお手紙を確認しました（全 ${catalog.letters.length} 通）',
        letters: refreshed,
      );
    } catch (_) {
      return SyncResult(
        success: false,
        message: 'オフラインまたは復号・接続できませんでした',
        letters: current,
      );
    }
  }

  /// Downloads a single summary-only letter's full payload on demand
  /// (e.g., an archived mini-game stored in `packages/<id>.json`) and caches it locally.
  Future<ItemFetchResult> fetchLetterDetail(Letter summary) async {
    if (!summary.needsDownload) {
      return ItemFetchResult(success: true, letter: summary);
    }

    // Check local downloaded cache and saved favorites first
    final downloaded = await _loadDownloadedItems();
    final cached = downloaded[summary.id];
    if (cached != null && !cached.needsDownload) {
      return ItemFetchResult(success: true, letter: cached);
    }
    final favorites = await loadSavedFavorites();
    final favCached = favorites[summary.id];
    if (favCached != null && !favCached.needsDownload) {
      return ItemFetchResult(success: true, letter: favCached);
    }

    // Resolve fetch URL (explicit contentUrl OR GAS relay `?action=item&id=...`)
    Uri? targetUri;
    if (summary.contentUrl != null && summary.contentUrl!.trim().isNotEmpty) {
      targetUri = Uri.tryParse(summary.contentUrl!.trim());
    } else {
      final baseUrl = await loadRemoteUrl();
      final baseUri = Uri.tryParse(baseUrl);
      if (baseUri != null && baseUri.hasScheme) {
        targetUri = _crypto.signRequest(
          baseUri,
          action: 'item',
          id: summary.id,
          file: summary.itemFile ?? '',
        );
      }
    }

    if (targetUri == null || !targetUri.hasScheme) {
      return ItemFetchResult(
        success: false,
        letter: summary,
        message: '個別ダウンロード先URLが設定されていません',
      );
    }

    try {
      final response =
          await _httpClient.get(targetUri).timeout(kCatalogFetchTimeout);
      if (response.statusCode != 200) {
        return ItemFetchResult(
          success: false,
          letter: summary,
          message: '取得エラー (HTTP ${response.statusCode})',
        );
      }

      final rawDecoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (rawDecoded is! Map<String, dynamic> || rawDecoded['error'] != null) {
        return ItemFetchResult(
          success: false,
          letter: summary,
          message: rawDecoded is Map && rawDecoded['error'] == 'unauthorized'
              ? '認証エラー（署名または端末時刻を確認してください）'
              : '手紙データが見つかりませんでした',
        );
      }

      final decoded = await _crypto.decodeEnvelope(rawDecoded);

      // Merge summary defaults with fetched full payload so partial files stay valid
      final mergedJson = <String, dynamic>{
        ...summary.toJson(),
        ...decoded,
      };
      final fullLetter = Letter.fromJson(mergedJson);
      await _saveDownloadedItem(fullLetter);
      return ItemFetchResult(success: true, letter: fullLetter);
    } catch (_) {
      return ItemFetchResult(
        success: false,
        letter: summary,
        message: 'オフラインまたは復号エラーでダウンロードできませんでした',
      );
    }
  }
}
