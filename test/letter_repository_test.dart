import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:post_biyori/models/letter.dart';
import 'package:post_biyori/services/delivery_crypto.dart';
import 'package:post_biyori/services/letter_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  test('Remote Drive catalog replaces bundled catalog while keeping favorites',
      () async {
    final testCrypto = DeliveryCrypto(
      aesKeyBase64: base64Encode(List<int>.generate(32, (i) => i + 1)),
      hmacSecret: 'test_hmac_secret_123456',
    );

    final remoteCatalog = {
      'schemaVersion': 1,
      'updatedAt': '2026-12-26T00:00:00Z',
      'letters': [
        {
          'id': '2026-12-26',
          'date': '2026-12-26',
          'displayDate': '12月26日',
          'genre': 'ほっこり',
          'type': 'story',
          'title': 'Drive だけの新しい手紙',
          'subtitle': '総入れ替えテスト',
          'envelopeColor': '#FFE3EC',
          'envelopeFlapColor': '#FFC2D6',
          'stampColor': '#FF85A1',
          'stampIcon': '📮',
          'paperColor': '#FFFDF7',
          'sizeKb': 2,
          'body': ['Drive の内容で上書きされました。'],
        },
      ],
    };
    final encryptedEnvelope = await testCrypto.encryptEnvelope(remoteCatalog);

    final client = MockClient((request) async {
      // Verify timestamped HMAC signature is attached and valid
      final ts = int.parse(request.url.queryParameters['ts']!);
      final expectedSig = testCrypto.computeSignature(
        timestampSeconds: ts,
        action: 'catalog',
      );
      expect(request.url.queryParameters['action'], 'catalog');
      expect(request.url.queryParameters['sig'], expectedSig);

      return http.Response.bytes(
        utf8.encode(jsonEncode(encryptedEnvelope)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final prefs = await SharedPreferences.getInstance();
    final repo = LetterRepository(
      prefs: prefs,
      httpClient: client,
      crypto: testCrypto,
    );

    // Before first sync, bundled letters are loaded
    final initial = await repo.loadLocalLetters();
    expect(initial.length, greaterThan(1));

    // Favorite one of the bundled letters
    final keptLetter = initial.first;
    await repo.saveFavoritesMap({keptLetter.id: keptLetter});

    // Sync encrypted catalog from remote Drive -> active feed becomes ONLY the 1 remote letter
    final sync = await repo.syncRemoteCatalog(
      overrideUrl: 'https://example.com/exec',
    );
    expect(sync.success, isTrue);
    expect(sync.letters.length, 1);
    expect(sync.letters.first.id, '2026-12-26');

    // Reloading from local cache keeps Drive as authoritative (1 letter)
    final reloaded = await repo.loadLocalLetters();
    expect(reloaded.length, 1);
    expect(reloaded.first.id, '2026-12-26');

    // Previously favorited letter still survives independently in たからばこ
    final favorites = await repo.loadSavedFavorites();
    expect(favorites.containsKey(keptLetter.id), isTrue);
  });

  test('Lazy encrypted mini-game package downloads individually and caches offline',
      () async {
    int networkCalls = 0;
    final testCrypto = DeliveryCrypto(
      aesKeyBase64: base64Encode(List<int>.generate(32, (i) => 200 - i)),
      hmacSecret: 'item_secret_987654',
    );

    final summaryCatalog = {
      'schemaVersion': 1,
      'updatedAt': '2026-12-26T00:00:00Z',
      'letters': [
        {
          'id': '2026-12-24',
          'date': '2026-12-24',
          'displayDate': '12月24日',
          'genre': 'ミニゲーム',
          'type': 'interactive',
          'gameMode': 'fullscreen',
          'title': '分割配信シューティング',
          'subtitle': 'オンデマンド取得テスト',
          'envelopeColor': '#E6E4FF',
          'envelopeFlapColor': '#C4BFFF',
          'stampColor': '#6C5CE7',
          'stampIcon': '🚀',
          'paperColor': '#F7F6FF',
          'sizeKb': 18,
          'itemFile': '2026-12-24.json',
        },
      ],
    };

    final fullPackage = {
      'id': '2026-12-24',
      'htmlContent': '<html><body>OK GAME</body></html>',
      'body': ['個別ダウンロード成功！'],
    };

    final encryptedCatalog = await testCrypto.encryptEnvelope(summaryCatalog);
    final encryptedItem = await testCrypto.encryptEnvelope(fullPackage);

    final client = MockClient((request) async {
      networkCalls++;
      final ts = int.parse(request.url.queryParameters['ts']!);
      if (request.url.queryParameters['action'] == 'item') {
        expect(request.url.queryParameters['id'], '2026-12-24');
        expect(request.url.queryParameters['file'], '2026-12-24.json');
        final expectedSig = testCrypto.computeSignature(
          timestampSeconds: ts,
          action: 'item',
          id: '2026-12-24',
          file: '2026-12-24.json',
        );
        expect(request.url.queryParameters['sig'], expectedSig);
        return http.Response.bytes(
          utf8.encode(jsonEncode(encryptedItem)),
          200,
        );
      }
      return http.Response.bytes(
        utf8.encode(jsonEncode(encryptedCatalog)),
        200,
      );
    });

    final prefs = await SharedPreferences.getInstance();
    final repo = LetterRepository(
      prefs: prefs,
      httpClient: client,
      crypto: testCrypto,
    );
    await repo.saveRemoteUrl('https://example.com/exec');

    final sync = await repo.syncRemoteCatalog();
    expect(sync.success, isTrue);
    expect(sync.letters.single.needsDownload, isTrue);
    expect(networkCalls, 1);

    // On-demand download fetches and decrypts only this item
    final fetched = await repo.fetchLetterDetail(sync.letters.single);
    expect(fetched.success, isTrue);
    expect(fetched.letter.needsDownload, isFalse);
    expect(fetched.letter.htmlContent, contains('OK GAME'));
    expect(networkCalls, 2);

    // Subsequent loads hydrate from local cache with zero extra network calls
    final hydratedList = await repo.loadLocalLetters();
    expect(hydratedList.single.needsDownload, isFalse);
    final fetchedAgain = await repo.fetchLetterDetail(
      Letter.fromJson(
        (summaryCatalog['letters']! as List).first as Map<String, dynamic>,
      ),
    );
    expect(fetchedAgain.success, isTrue);
    expect(fetchedAgain.letter.htmlContent, contains('OK GAME'));
    expect(networkCalls, 2);
  });

  test('Dart DeliveryCrypto decrypts encrypted envelopes and rejects tampering',
      () async {
    // 1. Always-run self-contained AES-256-GCM round-trip & tamper test (works in CI with zero secrets)
    final unitCrypto = DeliveryCrypto(
      aesKeyBase64: base64Encode(List<int>.generate(32, (i) => (i * 7 + 3) & 0xFF)),
      hmacSecret: 'unit-test-hmac-secret',
    );
    final samplePayload = {
      'schemaVersion': 1,
      'letters': [
        {'id': '2026-12-25', 'title': 'ポスト日和'},
      ],
    };
    final sealed = await unitCrypto.encryptEnvelope(samplePayload);
    expect(sealed['encrypted'], isTrue);
    final opened = await unitCrypto.decodeEnvelope(sealed);
    expect(opened, equals(samplePayload));

    final tamperedUnit = Map<String, dynamic>.from(sealed);
    final badUnitTag = base64Decode(tamperedUnit['tag'] as String);
    badUnitTag[0] ^= 0xFF;
    tamperedUnit['tag'] = base64Encode(badUnitTag);
    await expectLater(unitCrypto.decodeEnvelope(tamperedUnit), throwsA(anything));

    // 2. When local dev secrets & encrypted catalog exist, also verify real Node.js output
    final secretsFile = File('secrets/delivery_keys.json');
    final catalogFile = File('content/catalog.json');
    final pkgFile = File('content/packages/2026-12-24.json');
    if (secretsFile.existsSync() &&
        catalogFile.existsSync() &&
        pkgFile.existsSync()) {
      final secrets =
          jsonDecode(secretsFile.readAsStringSync()) as Map<String, dynamic>;
      final rawCatalog =
          jsonDecode(catalogFile.readAsStringSync()) as Map<String, dynamic>;
      final rawPkg =
          jsonDecode(pkgFile.readAsStringSync()) as Map<String, dynamic>;
      expect(rawCatalog['encrypted'], isTrue);
      final pkgEnvelope = rawPkg['v'] == 2
          ? rawPkg['payload'] as Map<String, dynamic>
          : rawPkg;
      expect(pkgEnvelope['encrypted'], isTrue);

      final localCrypto = DeliveryCrypto(
        aesKeyBase64: secrets['aesKeyBase64'] as String,
        hmacSecret: secrets['hmacSecret'] as String,
      );
      final plainCatalog = await localCrypto.decodeEnvelope(rawCatalog);
      expect(plainCatalog['schemaVersion'], 1);
      expect((plainCatalog['letters'] as List).length, greaterThanOrEqualTo(1));

      final plainPkg = await localCrypto.decodeEnvelope(pkgEnvelope);
      expect(plainPkg['id'], '2026-12-24');
      expect(plainPkg['htmlContent'], contains('STAR LETTER 60'));

      final tampered = Map<String, dynamic>.from(rawCatalog);
      final badTag = base64Decode(tampered['tag'] as String);
      badTag[0] ^= 0xFF;
      tampered['tag'] = base64Encode(badTag);
      await expectLater(localCrypto.decodeEnvelope(tampered), throwsA(anything));
    }
  });

  test('Unauthorized GAS response returns clear error without crashing',
      () async {
    final client = MockClient((_) async {
      return http.Response(jsonEncode({'error': 'unauthorized'}), 200);
    });
    final prefs = await SharedPreferences.getInstance();
    final repo = LetterRepository(prefs: prefs, httpClient: client);
    final sync = await repo.syncRemoteCatalog(
      overrideUrl: 'https://example.com/exec',
    );
    expect(sync.success, isFalse);
    expect(sync.message, contains('認証エラー'));
  });
}
