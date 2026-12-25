/**
 * Pure Web Crypto utilities for Post Biyori Cloudflare Worker:
 *  - HMAC-SHA256 timestamped request signing (Worker -> GAS)
 *  - AES-256-GCM envelope decryption (Drive encrypted catalog/packages -> plaintext JSON)
 */

export interface EncryptedEnvelope {
  encrypted: true;
  alg: string;
  v?: number;
  iv: string;
  tag: string;
  data: string;
}

const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder();

export function base64ToBytes(b64: string): Uint8Array {
  const binary = atob(b64.trim());
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

export function bytesToHex(bytes: Uint8Array): string {
  let out = "";
  for (let i = 0; i < bytes.length; i++) {
    out += bytes[i].toString(16).padStart(2, "0");
  }
  return out;
}

export function hexToBytes(hex: string): Uint8Array | null {
  const clean = hex.trim().toLowerCase();
  if (clean.length === 0 || clean.length % 2 !== 0 || !/^[0-9a-f]+$/.test(clean)) {
    return null;
  }
  const out = new Uint8Array(clean.length / 2);
  for (let i = 0; i < out.length; i++) {
    out[i] = Number.parseInt(clean.slice(i * 2, i * 2 + 2), 16);
  }
  return out;
}

export async function sha256Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", textEncoder.encode(text));
  return bytesToHex(new Uint8Array(digest));
}

/**
 * Verifies an admin HMAC-SHA256 signature using Web Crypto's constant-time `verify`.
 * canonical = `${ts}:${action}:${id}:${payloadHash}`
 */
export async function verifyAdminHmacSignature(params: {
  timestampSeconds: number;
  action: "publish" | "delete";
  id: string;
  payloadHash: string;
  signatureHex: string;
  adminSecret: string;
  nowSeconds?: number;
  maxSkewSeconds?: number;
}): Promise<boolean> {
  const maxSkew = params.maxSkewSeconds ?? 300;
  const now = params.nowSeconds ?? Math.floor(Date.now() / 1000);
  if (!Number.isFinite(params.timestampSeconds) || Math.abs(now - params.timestampSeconds) > maxSkew) {
    return false;
  }
  const sigBytes = hexToBytes(params.signatureHex);
  if (!sigBytes || sigBytes.length !== 32) {
    return false;
  }
  const canonical = `${params.timestampSeconds}:${params.action}:${params.id}:${params.payloadHash}`;
  const key = await crypto.subtle.importKey(
    "raw",
    textEncoder.encode(params.adminSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["verify"],
  );
  return crypto.subtle.verify(
    "HMAC",
    key,
    sigBytes,
    textEncoder.encode(canonical),
  );
}

/**
 * Computes the HMAC-SHA256 hex signature matching `tools/gas_drive_relay.gs`:
 * canonical = `${ts}:${action}:${id}:${file}`
 */
export async function computeGasHmacSignature(params: {
  timestampSeconds: number;
  action: string;
  id?: string;
  file?: string;
  hmacSecret: string;
}): Promise<string> {
  const canonical = `${params.timestampSeconds}:${params.action}:${params.id ?? ""}:${params.file ?? ""}`;
  const key = await crypto.subtle.importKey(
    "raw",
    textEncoder.encode(params.hmacSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sigBuf = await crypto.subtle.sign(
    "HMAC",
    key,
    textEncoder.encode(canonical),
  );
  return bytesToHex(new Uint8Array(sigBuf));
}

/**
 * Builds a signed GAS Web App URL with `action`, optional `id`/`file`, `ts`, and `sig`.
 */
export async function buildSignedGasUrl(params: {
  gasUrl: string;
  hmacSecret: string;
  action: "catalog" | "item";
  id?: string;
  file?: string;
  timestampSeconds?: number;
}): Promise<string> {
  const ts = params.timestampSeconds ?? Math.floor(Date.now() / 1000);
  const url = new URL(params.gasUrl);
  url.searchParams.set("action", params.action);
  if (params.id) url.searchParams.set("id", params.id);
  if (params.file) url.searchParams.set("file", params.file);

  if (params.hmacSecret.trim().length > 0) {
    const sig = await computeGasHmacSignature({
      timestampSeconds: ts,
      action: params.action,
      id: params.id ?? "",
      file: params.file ?? "",
      hmacSecret: params.hmacSecret.trim(),
    });
    url.searchParams.set("ts", String(ts));
    url.searchParams.set("sig", sig);
  }
  return url.toString();
}

export function isEncryptedEnvelope(value: unknown): value is EncryptedEnvelope {
  if (!value || typeof value !== "object") return false;
  const obj = value as Record<string, unknown>;
  return (
    obj.encrypted === true &&
    typeof obj.alg === "string" &&
    typeof obj.iv === "string" &&
    typeof obj.tag === "string" &&
    typeof obj.data === "string"
  );
}

/**
 * Decrypts a `tools/build_catalog.py` AES-256-GCM v1 envelope.
 * If the payload is already plaintext, returns it unchanged.
 */
export async function decodeEnvelope(
  payload: unknown,
  aesKeyBase64: string,
): Promise<unknown> {
  if (!isEncryptedEnvelope(payload)) {
    return payload;
  }
  if (payload.alg !== "AES-256-GCM") {
    throw new Error(`Unsupported cipher: ${payload.alg}`);
  }
  if (!aesKeyBase64.trim()) {
    throw new Error("AES_KEY secret is not configured");
  }

  const keyBytes = base64ToBytes(aesKeyBase64);
  if (keyBytes.length !== 32) {
    throw new Error("Invalid AES-256 key length");
  }

  const iv = base64ToBytes(payload.iv);
  const cipherBytes = base64ToBytes(payload.data);
  const tagBytes = base64ToBytes(payload.tag);

  // Web Crypto AES-GCM expects ciphertext concatenated with the 16-byte auth tag.
  const combined = new Uint8Array(cipherBytes.length + tagBytes.length);
  combined.set(cipherBytes, 0);
  combined.set(tagBytes, cipherBytes.length);

  const key = await crypto.subtle.importKey(
    "raw",
    keyBytes,
    { name: "AES-GCM" },
    false,
    ["decrypt"],
  );

  const clearBuf = await crypto.subtle.decrypt(
    { name: "AES-GCM", iv },
    key,
    combined,
  );
  return JSON.parse(textDecoder.decode(clearBuf));
}

interface DynamicV2CatalogResponse {
  schemaVersion: 2;
  updatedAt?: string;
  baseCatalog?: unknown;
  dynamicMetas: unknown[];
}

function isDynamicV2Catalog(value: unknown): value is DynamicV2CatalogResponse {
  if (!value || typeof value !== "object") return false;
  const obj = value as Record<string, unknown>;
  return obj.schemaVersion === 2 && Array.isArray(obj.dynamicMetas);
}

/**
 * Decodes either a legacy v1 catalog (encrypted or plaintext) or a v2 dynamic
 * catalog combining an optional `baseCatalog` with per-item `packages/*.json`
 * meta envelopes, returning the standard v1 `{ schemaVersion: 1, letters: [...] }`
 * shape expected by Flutter clients.
 */
export async function decodeCatalogResponse(
  rawJson: unknown,
  aesKeyBase64: string,
): Promise<unknown> {
  if (!isDynamicV2Catalog(rawJson)) {
    return aesKeyBase64 ? decodeEnvelope(rawJson, aesKeyBase64) : rawJson;
  }

  const byId = new Map<string, Record<string, unknown>>();

  if (rawJson.baseCatalog) {
    const decodedBase = aesKeyBase64
      ? await decodeEnvelope(rawJson.baseCatalog, aesKeyBase64)
      : rawJson.baseCatalog;
    if (
      decodedBase &&
      typeof decodedBase === "object" &&
      Array.isArray((decodedBase as Record<string, unknown>).letters)
    ) {
      for (const entry of (decodedBase as { letters: unknown[] }).letters) {
        if (entry && typeof entry === "object" && typeof (entry as Record<string, unknown>).id === "string") {
          const letter = entry as Record<string, unknown>;
          byId.set(letter.id as string, letter);
        }
      }
    }
  }

  const decodedDynamic = await Promise.all(
    rawJson.dynamicMetas.map((meta) =>
      aesKeyBase64 ? decodeEnvelope(meta, aesKeyBase64) : Promise.resolve(meta),
    ),
  );

  for (const entry of decodedDynamic) {
    if (entry && typeof entry === "object" && typeof (entry as Record<string, unknown>).id === "string") {
      const letter = entry as Record<string, unknown>;
      byId.set(letter.id as string, letter);
    }
  }

  const merged = Array.from(byId.values()).sort((a, b) => {
    const ka = `${String(a.date ?? "")}_${String(a.id ?? "")}`;
    const kb = `${String(b.date ?? "")}_${String(b.id ?? "")}`;
    return kb.localeCompare(ka);
  });

  return {
    schemaVersion: 1,
    updatedAt: rawJson.updatedAt ?? new Date().toISOString(),
    letters: merged,
  };
}
