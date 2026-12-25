/**
 * ポスト日和 — Google Drive 配信＆追記型公開リレー (Google Apps Script)
 *
 * セキュリティ仕様:
 *   - 読み取り（doGet）:
 *       スクリプト プロパティ `HMAC_SECRET` が設定されている場合、
 *       Cloudflare Workers からの「現在時刻(ts) ±10分以内 ＋ HMAC-SHA256 署名(sig)」を検証。
 *       `packages/` 内の v2 追記パッケージ（{ v: 2, meta, payload }）を自動スキャンし、
 *       既存の `catalog.json` と合流して返します（catalog.json の上書き不要！）。
 *   - 書き込み（doPost / 追記・取り下げ専用）:
 *       読み取りとは別の管理者専用プロパティ `ADMIN_HMAC_SECRET` が設定されている場合のみ有効。
 *       「現在時刻(ts) ±5分以内 ＋ action/id/本文ハッシュに対する HMAC-SHA256 署名」を検証し、
 *       一致したリクエストのみ `packages/<id>.json` を作成・更新・ゴミ箱移動します。
 *   - GAS 側には AES 復号鍵（AES_KEY）を一切保持しません（ゼロ知識リレー）。
 *
 * 初回セットアップ（スクリプト プロパティの設定）:
 *   1. Apps Script 左メニュー「プロジェクトの設定（歯車）」→「スクリプト プロパティ」
 *   2. 必須プロパティ:
 *        - `DRIVE_FOLDER_ID`   : 配信用 Drive フォルダ ID
 *        - `HMAC_SECRET`       : secrets/delivery_keys.json の `hmacSecret`（読み取り用）
 *        - `ADMIN_HMAC_SECRET` : secrets/delivery_keys.json の `adminHmacSecret`（自動公開用）
 *   3. 右上「デプロイ」→「デプロイを管理」→ 鉛筆アイコン →「新バージョン」→「デプロイ」
 *      （この手順なら既存の URL は変わりません！）
 */

const CATALOG_FILENAME = 'catalog.json';
const PACKAGES_FOLDER_NAME = 'packages';
const MAX_CLOCK_SKEW_SEC = 600;       // 読み取り: ±10分
const MAX_ADMIN_CLOCK_SKEW_SEC = 300; // 書き込み: ±5分
const SAFE_ID_PATTERN = /^[a-zA-Z0-9._-]{1,64}$/;
const SAFE_FILE_PATTERN = /^[a-zA-Z0-9._-]{1,80}\.json$/;

function doGet(e) {
  try {
    const params = (e && e.parameter) ? e.parameter : {};
    const action = String(params.action || 'catalog').trim();
    const id = String(params.id || '').trim();
    const file = String(params.file || '').trim();
    const props = PropertiesService.getScriptProperties();

    // 1. HMAC-SHA256 署名＆タイムスタンプ検証（HMAC_SECRET 設定時に必須）
    const secret = props.getProperty('HMAC_SECRET');
    if (secret && secret.trim().length > 0) {
      if (!verifyReadHmac(params, action, id, file, secret.trim())) {
        return jsonResponse({ error: 'unauthorized' });
      }
    }

    const folderId = (props.getProperty('DRIVE_FOLDER_ID') || '').trim();
    if (!folderId) {
      return jsonResponse({ error: 'folder_not_configured' });
    }

    const folder = DriveApp.getFolderById(folderId);

    // 2. 個別手紙・ミニゲームのオンデマンド取得
    if (action === 'item') {
      const requested = (file || (id ? id + '.json' : '')).trim();
      if (!requested || !SAFE_FILE_PATTERN.test(requested)) {
        return jsonResponse({ error: 'invalid item filename' });
      }

      const itemFile = findPackageFile(folder, requested);
      if (!itemFile) {
        return jsonResponse({ error: 'item not found' });
      }

      const itemData = JSON.parse(itemFile.getBlob().getDataAsString('UTF-8'));
      // v2 追記型パッケージ（{ v: 2, meta, payload }）の場合は payload 側を返す
      if (itemData && itemData.v === 2 && itemData.payload) {
        return jsonResponse(itemData.payload);
      }
      if (itemData.encrypted !== true) {
        resolveImageUrl(folder, itemData);
      }
      return jsonResponse(itemData);
    }

    // 3. デフォルト: catalog.json ＋ packages/ 内 v2 追記パッケージを統合返却
    let baseCatalog = null;
    const files = folder.getFilesByName(CATALOG_FILENAME);
    if (files.hasNext()) {
      const catalogFile = files.next();
      baseCatalog = JSON.parse(catalogFile.getBlob().getDataAsString('UTF-8'));
      if (baseCatalog.encrypted !== true && Array.isArray(baseCatalog.letters)) {
        baseCatalog.letters = baseCatalog.letters.map(function(letter) {
          resolveImageUrl(folder, letter);
          return letter;
        });
      }
    }

    const dynamicMetas = collectV2PackageMetas(folder);

    if (dynamicMetas.length === 0) {
      if (!baseCatalog) {
        return jsonResponse({ error: 'catalog.json not found in folder' });
      }
      return jsonResponse(baseCatalog);
    }

    return jsonResponse({
      schemaVersion: 2,
      updatedAt: new Date().toISOString(),
      baseCatalog: baseCatalog,
      dynamicMetas: dynamicMetas
    });
  } catch (err) {
    return jsonResponse({ error: 'server_error' });
  }
}

/**
 * 管理者専用エンドポイント: `packages/<id>.json` の追加・更新・削除（ゴミ箱移動）
 * `ADMIN_HMAC_SECRET` が未設定のあいだは安全のため常に拒否します。
 */
function doPost(e) {
  try {
    const props = PropertiesService.getScriptProperties();
    const adminSecret = (props.getProperty('ADMIN_HMAC_SECRET') || '').trim();
    if (!adminSecret) {
      return jsonResponse({ error: 'publish_disabled' });
    }

    const folderId = (props.getProperty('DRIVE_FOLDER_ID') || '').trim();
    if (!folderId) {
      return jsonResponse({ error: 'folder_not_configured' });
    }

    const rawBody = (e && e.postData && e.postData.contents) ? e.postData.contents : '';
    if (!rawBody) {
      return jsonResponse({ error: 'empty_body' });
    }

    const body = JSON.parse(rawBody);
    const action = String(body.action || '').trim();
    const id = String(body.id || '').trim();
    const ts = parseInt(body.ts, 10);
    const sig = String(body.sig || '').trim().toLowerCase();
    const payloadHash = String(body.payloadHash || '').trim().toLowerCase();

    if ((action !== 'publish' && action !== 'delete') || !SAFE_ID_PATTERN.test(id)) {
      return jsonResponse({ error: 'invalid_request' });
    }

    if (!isFinite(ts) || !sig) {
      return jsonResponse({ error: 'unauthorized' });
    }

    const nowSec = Math.floor(Date.now() / 1000);
    if (Math.abs(nowSec - ts) > MAX_ADMIN_CLOCK_SKEW_SEC) {
      return jsonResponse({ error: 'unauthorized' });
    }

    let serializedPkg = '';
    if (action === 'publish') {
      serializedPkg = String(body.packageJson || '');
      if (!serializedPkg) {
        return jsonResponse({ error: 'missing_package_json' });
      }
      const parsedPkg = JSON.parse(serializedPkg);
      if (!parsedPkg || parsedPkg.v !== 2 || !parsedPkg.meta || !parsedPkg.payload) {
        return jsonResponse({ error: 'invalid_package_format' });
      }
      const actualHash = sha256Hex(serializedPkg);
      if (!constantTimeEqual(actualHash, payloadHash)) {
        return jsonResponse({ error: 'hash_mismatch' });
      }
    }

    const canonical = ts + ':' + action + ':' + id + ':' + (action === 'publish' ? payloadHash : 'delete');
    const expectedSig = hmacSha256Hex(canonical, adminSecret);
    if (!constantTimeEqual(expectedSig, sig)) {
      return jsonResponse({ error: 'unauthorized' });
    }

    const rootFolder = DriveApp.getFolderById(folderId);
    const pkgFolder = getOrCreatePackagesFolder(rootFolder);
    const filename = id + '.json';

    if (action === 'delete') {
      const existing = pkgFolder.getFilesByName(filename);
      let trashed = 0;
      while (existing.hasNext()) {
        existing.next().setTrashed(true);
        trashed++;
      }
      return jsonResponse({ ok: true, action: 'delete', id: id, trashed: trashed });
    }

    // publish: 同名ファイルがあれば安全に中身更新、なければ新規作成
    const existingFiles = pkgFolder.getFilesByName(filename);
    if (existingFiles.hasNext()) {
      const f = existingFiles.next();
      f.setContent(serializedPkg);
      return jsonResponse({ ok: true, action: 'publish', id: id, file: filename, updated: true });
    } else {
      pkgFolder.createFile(filename, serializedPkg, MimeType.PLAIN_TEXT);
      return jsonResponse({ ok: true, action: 'publish', id: id, file: filename, updated: false });
    }
  } catch (err) {
    return jsonResponse({ error: 'server_error' });
  }
}

function collectV2PackageMetas(rootFolder) {
  const metas = [];
  const subFolders = rootFolder.getFoldersByName(PACKAGES_FOLDER_NAME);
  if (!subFolders.hasNext()) {
    return metas;
  }
  const pkgFolder = subFolders.next();
  const iter = pkgFolder.getFiles();
  while (iter.hasNext()) {
    const f = iter.next();
    const name = f.getName();
    if (!SAFE_FILE_PATTERN.test(name)) continue;
    try {
      const parsed = JSON.parse(f.getBlob().getDataAsString('UTF-8'));
      if (parsed && parsed.v === 2 && parsed.meta) {
        metas.push(parsed.meta);
      }
    } catch (_) {
      // 不正なファイルは無視して他を止めない
    }
  }
  return metas;
}

function getOrCreatePackagesFolder(rootFolder) {
  const subFolders = rootFolder.getFoldersByName(PACKAGES_FOLDER_NAME);
  if (subFolders.hasNext()) {
    return subFolders.next();
  }
  return rootFolder.createFolder(PACKAGES_FOLDER_NAME);
}

function verifyReadHmac(params, action, id, file, secret) {
  const ts = parseInt(params.ts, 10);
  const sig = String(params.sig || '').trim().toLowerCase();
  if (!isFinite(ts) || !sig) {
    return false;
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (Math.abs(nowSec - ts) > MAX_CLOCK_SKEW_SEC) {
    return false;
  }

  const canonical = ts + ':' + action + ':' + id + ':' + file;
  const expectedHex = hmacSha256Hex(canonical, secret);
  return constantTimeEqual(expectedHex, sig);
}

function hmacSha256Hex(message, secret) {
  const rawSig = Utilities.computeHmacSha256Signature(
    message,
    secret,
    Utilities.Charset.UTF_8
  );
  return bytesToHex(rawSig);
}

function sha256Hex(text) {
  const raw = Utilities.computeDigest(
    Utilities.DigestAlgorithm.SHA_256,
    text,
    Utilities.Charset.UTF_8
  );
  return bytesToHex(raw);
}

function bytesToHex(bytes) {
  let out = '';
  for (let i = 0; i < bytes.length; i++) {
    const v = (bytes[i] + 256) % 256;
    out += (v < 16 ? '0' : '') + v.toString(16);
  }
  return out;
}

function constantTimeEqual(a, b) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function findPackageFile(rootFolder, filename) {
  const subFolders = rootFolder.getFoldersByName(PACKAGES_FOLDER_NAME);
  if (subFolders.hasNext()) {
    const pkgFolder = subFolders.next();
    const pkgFiles = pkgFolder.getFilesByName(filename);
    if (pkgFiles.hasNext()) {
      return pkgFiles.next();
    }
  }
  const rootFiles = rootFolder.getFilesByName(filename);
  if (rootFiles.hasNext()) {
    return rootFiles.next();
  }
  return null;
}

function resolveImageUrl(folder, letter) {
  if (letter && letter.imageFile && !letter.imageUrl) {
    const imgFiles = folder.getFilesByName(letter.imageFile);
    if (imgFiles.hasNext()) {
      const imgFile = imgFiles.next();
      letter.imageUrl = 'https://drive.google.com/uc?export=view&id=' + imgFile.getId();
    }
  }
}

function jsonResponse(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
