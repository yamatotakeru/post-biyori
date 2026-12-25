/**
 * ポスト日和 — Google Drive 配信リレー (Google Apps Script / 読み取り専用)
 *
 * セキュリティ仕様:
 *   - 読み取り専用（doGet のみ。ファイルの書き込み・変更・削除処理は一切ありません）
 *   - スクリプト プロパティ `DRIVE_FOLDER_ID` で対象フォルダを指定（ソースへ直書き不要）
 *   - スクリプト プロパティ `HMAC_SECRET` が設定されている場合、
 *     Cloudflare Workers（またはアプリ）からの「現在時刻(ts) ±10分以内 ＋ HMAC-SHA256 署名(sig)」
 *     を検証し、一致しないリクエスト（ブラウザ直叩き・期限切れURL・改ざん等）は即拒否します。
 *   - `catalog.json` / `packages/*.json` が AES-256-GCM 暗号化済みの場合は、
 *     暗号エンベロープをそのまま返します（GAS 側にも復号鍵は不要です）。
 *
 * 初回セットアップ（スクリプト プロパティの設定）:
 *   1. Apps Script 左メニュー「プロジェクトの設定（歯車）」→「スクリプト プロパティ」
 *   2. プロパティ名: `DRIVE_FOLDER_ID` / 値: 配信用 Drive フォルダ ID
 *   3. プロパティ名: `HMAC_SECRET` / 値: 手元の `secrets/delivery_keys.json` 内の `hmacSecret`
 *   4. 右上「デプロイ」→「デプロイを管理」→ 鉛筆アイコン →「新バージョン」→「デプロイ」
 *      （この手順なら既存の URL は変わりません！）
 */

const CATALOG_FILENAME = 'catalog.json';
const PACKAGES_FOLDER_NAME = 'packages';
const MAX_CLOCK_SKEW_SEC = 600; // ±10分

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
      if (!verifyHmac(params, action, id, file, secret.trim())) {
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
      if (!requested || !/^[a-zA-Z0-9._-]+\.json$/.test(requested)) {
        return jsonResponse({ error: 'invalid item filename' });
      }

      const itemFile = findPackageFile(folder, requested);
      if (!itemFile) {
        return jsonResponse({ error: 'item not found' });
      }

      const itemData = JSON.parse(itemFile.getBlob().getDataAsString('UTF-8'));
      if (itemData.encrypted !== true) {
        resolveImageUrl(folder, itemData);
      }
      return jsonResponse(itemData);
    }

    // 3. デフォルト: catalog.json を返す
    const files = folder.getFilesByName(CATALOG_FILENAME);
    if (!files.hasNext()) {
      return jsonResponse({ error: 'catalog.json not found in folder' });
    }

    const catalogFile = files.next();
    const catalog = JSON.parse(catalogFile.getBlob().getDataAsString('UTF-8'));

    // 暗号化エンベロープの場合はそのまま返却、平文時のみ imageFile を補完
    if (catalog.encrypted !== true && Array.isArray(catalog.letters)) {
      catalog.letters = catalog.letters.map(function(letter) {
        resolveImageUrl(folder, letter);
        return letter;
      });
    }

    return jsonResponse(catalog);
  } catch (err) {
    return jsonResponse({ error: 'server_error' });
  }
}

function verifyHmac(params, action, id, file, secret) {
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
  const rawSig = Utilities.computeHmacSha256Signature(
    canonical,
    secret,
    Utilities.Charset.UTF_8
  );
  const expectedHex = bytesToHex(rawSig);
  return constantTimeEqual(expectedHex, sig);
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
