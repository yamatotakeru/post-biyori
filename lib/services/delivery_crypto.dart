import 'dart:convert';

import 'package:crypto/crypto.dart' as hash_crypto;
import 'package:cryptography/cryptography.dart';

/// Optional compile-time secrets for direct GAS mode (empty by default).
///
/// Recommended production architecture (both Web and Mobile):
///   Point `REMOTE_CATALOG_URL` to the Cloudflare Worker (`workers/post-biyori-api/`),
///   which holds `GAS_URL`, `HMAC_SECRET`, and `AES_KEY` server-side so zero
///   secrets are ever embedded in the client binary or browser bundle.
const String kCatalogAesKeyBase64 = String.fromEnvironment(
  'CATALOG_AES_KEY',
  defaultValue: '',
);
const String kGasHmacSecret = String.fromEnvironment(
  'GAS_HMAC_SECRET',
  defaultValue: '',
);

/// Handles HMAC-SHA256 timestamped request signing (App -> GAS) and
/// AES-256-GCM envelope decryption for protected catalog and mini-game payloads.
class DeliveryCrypto {
  DeliveryCrypto({
    String? aesKeyBase64,
    String? hmacSecret,
  })  : _aesKeyBase64 = (aesKeyBase64 ?? kCatalogAesKeyBase64).trim(),
        _hmacSecret = (hmacSecret ?? kGasHmacSecret).trim();

  final String _aesKeyBase64;
  final String _hmacSecret;

  static final AesGcm _aesGcm = AesGcm.with256bits();

  bool get hasHmacSecret => _hmacSecret.isNotEmpty;
  bool get hasAesKey => _aesKeyBase64.isNotEmpty;

  /// Canonical message shared with Google Apps Script (`gas_drive_relay.gs`):
  /// `"$ts:$action:$id:$file"`
  static String buildCanonicalMessage({
    required int timestampSeconds,
    required String action,
    String id = '',
    String file = '',
  }) {
    return '$timestampSeconds:$action:$id:$file';
  }

  String computeSignature({
    required int timestampSeconds,
    required String action,
    String id = '',
    String file = '',
  }) {
    final canonical = buildCanonicalMessage(
      timestampSeconds: timestampSeconds,
      action: action,
      id: id,
      file: file,
    );
    final hmac = hash_crypto.Hmac(hash_crypto.sha256, utf8.encode(_hmacSecret));
    return hmac.convert(utf8.encode(canonical)).toString();
  }

  /// Appends `action`, optional `id`/`file`, and timestamped `ts`/`sig` query params.
  Uri signRequest(
    Uri baseUri, {
    required String action,
    String id = '',
    String file = '',
    int? timestampSeconds,
  }) {
    final params = Map<String, String>.from(baseUri.queryParameters);
    params['action'] = action;
    if (id.isNotEmpty) params['id'] = id;
    if (file.isNotEmpty) params['file'] = file;

    if (hasHmacSecret) {
      final ts =
          timestampSeconds ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
      params['ts'] = ts.toString();
      params['sig'] = computeSignature(
        timestampSeconds: ts,
        action: action,
        id: id,
        file: file,
      );
    }

    return baseUri.replace(queryParameters: params);
  }

  /// Decrypts an AES-256-GCM encrypted JSON envelope if `encrypted == true`.
  /// Returns plaintext JSON maps unchanged for backward compatibility.
  Future<Map<String, dynamic>> decodeEnvelope(
    Map<String, dynamic> rawJson,
  ) async {
    if (rawJson['encrypted'] != true) {
      return rawJson;
    }

    if (!hasAesKey) {
      throw const FormatException('AES復号鍵が設定されていません');
    }

    final alg = rawJson['alg']?.toString();
    if (alg != 'AES-256-GCM') {
      throw FormatException('未対応の暗号方式です: $alg');
    }

    final ivB64 = rawJson['iv']?.toString() ?? '';
    final tagB64 = rawJson['tag']?.toString() ?? '';
    final dataB64 = rawJson['data']?.toString() ?? '';
    if (ivB64.isEmpty || tagB64.isEmpty || dataB64.isEmpty) {
      throw const FormatException('暗号データの形式が不正です');
    }

    final secretKey = SecretKey(base64Decode(_aesKeyBase64));
    final secretBox = SecretBox(
      base64Decode(dataB64),
      nonce: base64Decode(ivB64),
      mac: Mac(base64Decode(tagB64)),
    );

    final clearBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: secretKey,
    );
    final decoded = jsonDecode(utf8.decode(clearBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('復号後のJSON形式が不正です');
    }
    return decoded;
  }

  /// Encrypts a JSON map into the same `AES-256-GCM` v1 envelope format
  /// produced by `tools/build_catalog.py` (useful for tests).
  Future<Map<String, dynamic>> encryptEnvelope(
    Map<String, dynamic> plainJson,
  ) async {
    if (!hasAesKey) {
      throw const FormatException('AES暗号鍵が設定されていません');
    }
    final secretKey = SecretKey(base64Decode(_aesKeyBase64));
    final nonce = _aesGcm.newNonce();
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(jsonEncode(plainJson)),
      secretKey: secretKey,
      nonce: nonce,
    );
    return {
      'encrypted': true,
      'alg': 'AES-256-GCM',
      'v': 1,
      'iv': base64Encode(secretBox.nonce),
      'tag': base64Encode(secretBox.mac.bytes),
      'data': base64Encode(secretBox.cipherText),
    };
  }
}
