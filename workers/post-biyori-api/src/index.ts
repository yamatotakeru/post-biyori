import {
  buildSignedGasUrl,
  decodeCatalogResponse,
  decodeEnvelope,
  sha256Hex,
  verifyAdminHmacSignature,
} from "./crypto";

interface RuntimeBindings {
  CONTENT_KV?: KVNamespace;
  ADMIN_HMAC_SECRET?: string;
  AES_KEY?: string;
  // Legacy fallback (optional once migrated to Workers KV)
  GAS_URL?: string;
  HMAC_SECRET?: string;
}

type WorkerEnv = Env & RuntimeBindings;

interface KvItemMetadata {
  summary?: Record<string, unknown>;
  overflow?: boolean;
}

const KV_PREFIX = "item:";
const MAX_KV_META_BYTES = 950;
const SAFE_ID_RE = /^[a-zA-Z0-9._-]{1,80}$/;
const SAFE_FILE_RE = /^[a-zA-Z0-9._-]{1,80}\.json$/;

const textEncoder = new TextEncoder();

function isOriginAllowed(origin: string | null, allowedConfig: string): boolean {
  if (!origin) return true; // Non-browser clients (e.g. Android/iOS native apps, CLI)
  const rules = allowedConfig
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  if (rules.length === 0) return false;

  for (const rule of rules) {
    if (rule === "*") return true;
    if (rule === origin) return true;
    if (rule.endsWith(":*")) {
      const prefix = rule.slice(0, -1);
      if (origin.startsWith(prefix) && /^\d+$/.test(origin.slice(prefix.length))) {
        return true;
      }
    }
  }
  return false;
}

function buildCorsHeaders(
  origin: string | null,
  allowedConfig: string,
): Record<string, string> {
  const headers: Record<string, string> = {
    "Access-Control-Allow-Methods": "GET, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
  if (origin && isOriginAllowed(origin, allowedConfig)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

function jsonResponse(
  body: unknown,
  status: number,
  extraHeaders: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "X-Content-Type-Options": "nosniff",
      ...extraHeaders,
    },
  });
}

function makeCatalogCacheKey(origin: string): Request {
  const u = new URL(origin);
  u.pathname = "/cache/catalog";
  return new Request(u.toString(), { method: "GET" });
}

function makeItemCacheKey(origin: string, id: string, file: string): Request {
  const u = new URL(origin);
  u.pathname = "/cache/item";
  u.searchParams.set("id", id);
  u.searchParams.set("file", file);
  return new Request(u.toString(), { method: "GET" });
}

async function purgeCachesForItem(origin: string, id: string): Promise<void> {
  const cache = caches.default;
  const filename = `${id}.json`;
  await Promise.all([
    cache.delete(makeCatalogCacheKey(origin)),
    cache.delete(makeItemCacheKey(origin, id, "")),
    cache.delete(makeItemCacheKey(origin, "", filename)),
    cache.delete(makeItemCacheKey(origin, id, filename)),
  ]);
}

async function loadCatalogFromKv(
  kv: KVNamespace,
  aesKey: string,
): Promise<{ schemaVersion: number; updatedAt: string; letters: Record<string, unknown>[] } | null> {
  const keys: KVNamespaceListKey<KvItemMetadata, string>[] = [];
  let cursor: string | undefined;
  let guard = 0;

  do {
    const page = await kv.list<KvItemMetadata>({ prefix: KV_PREFIX, cursor });
    keys.push(...page.keys);
    cursor = page.list_complete ? undefined : page.cursor;
    guard++;
  } while (cursor && guard < 20);

  if (keys.length === 0) {
    return null;
  }

  const letters: Record<string, unknown>[] = [];
  const overflowKeys: string[] = [];

  for (const k of keys) {
    const meta = k.metadata;
    if (meta && meta.summary && typeof meta.summary === "object") {
      letters.push(meta.summary);
    } else {
      overflowKeys.push(k.name);
    }
  }

  if (overflowKeys.length > 0) {
    const fetched = await Promise.all(overflowKeys.map((name) => kv.get(name)));
    for (const raw of fetched) {
      if (!raw) continue;
      try {
        const parsed = JSON.parse(raw) as Record<string, unknown>;
        const target = parsed.v === 2 && parsed.meta ? parsed.meta : parsed;
        const decoded = aesKey ? await decodeEnvelope(target, aesKey) : target;
        if (decoded && typeof decoded === "object") {
          letters.push(decoded as Record<string, unknown>);
        }
      } catch (_) {
        // Skip malformed entry rather than breaking the entire feed
      }
    }
  }

  letters.sort((a, b) => {
    const ka = `${String(a.date ?? "")}_${String(a.id ?? "")}`;
    const kb = `${String(b.date ?? "")}_${String(b.id ?? "")}`;
    return kb.localeCompare(ka);
  });

  return {
    schemaVersion: 1,
    updatedAt: new Date().toISOString(),
    letters,
  };
}

async function loadItemFromKv(
  kv: KVNamespace,
  itemId: string,
  aesKey: string,
): Promise<unknown | null> {
  const raw = await kv.get(`${KV_PREFIX}${itemId}`);
  if (!raw) return null;
  const parsed = JSON.parse(raw) as Record<string, unknown>;
  const target = parsed.v === 2 && parsed.payload ? parsed.payload : parsed;
  return aesKey ? decodeEnvelope(target, aesKey) : target;
}

async function handleAdminPost(
  request: Request,
  env: WorkerEnv,
  url: URL,
  startMs: number,
): Promise<Response> {
  const adminSecret = (env.ADMIN_HMAC_SECRET ?? "").trim();
  if (!adminSecret) {
    return jsonResponse({ error: "publish_disabled" }, 503);
  }
  const kv = env.CONTENT_KV;
  if (!kv) {
    return jsonResponse({ error: "kv_not_bound" }, 503);
  }

  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "invalid_json" }, 400);
  }

  const action =
    url.pathname === "/admin/delete" || body.action === "delete"
      ? "delete"
      : url.pathname === "/admin/publish" || body.action === "publish"
        ? "publish"
        : null;
  if (!action) {
    return jsonResponse({ error: "invalid_action" }, 400);
  }

  const id = String(body.id ?? "").trim();
  const ts = Number(body.ts);
  const sig = String(body.sig ?? "").trim();
  if (!SAFE_ID_RE.test(id)) {
    return jsonResponse({ error: "invalid_item_id" }, 400);
  }

  const packageJson = action === "publish" ? String(body.packageJson ?? "") : "";
  const payloadHash =
    action === "publish" ? String(body.payloadHash ?? "").trim().toLowerCase() : "delete";

  if (action === "publish") {
    if (!packageJson) {
      return jsonResponse({ error: "missing_package_json" }, 400);
    }
    const actualHash = await sha256Hex(packageJson);
    if (actualHash !== payloadHash) {
      return jsonResponse({ error: "hash_mismatch" }, 400);
    }
  }

  const valid = await verifyAdminHmacSignature({
    timestampSeconds: ts,
    action,
    id,
    payloadHash,
    signatureHex: sig,
    adminSecret,
  });
  if (!valid) {
    console.log(JSON.stringify({ event: "admin_unauthorized", action, id }));
    return jsonResponse({ error: "unauthorized" }, 401);
  }

  if (action === "delete") {
    await kv.delete(`${KV_PREFIX}${id}`);
    await purgeCachesForItem(url.origin, id);
    console.log(
      JSON.stringify({
        event: "admin_delete",
        id,
        durationMs: Date.now() - startMs,
      }),
    );
    return jsonResponse({ ok: true, storage: "kv", action: "delete", id }, 200);
  }

  // Validate v2 package and extract compact summary for fast KV list() metadata
  let parsedPkg: Record<string, unknown>;
  try {
    parsedPkg = JSON.parse(packageJson) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: "invalid_package_json" }, 400);
  }
  if (parsedPkg.v !== 2 || !parsedPkg.meta || !parsedPkg.payload) {
    return jsonResponse({ error: "invalid_package_format" }, 400);
  }

  const aesKey = (env.AES_KEY ?? "").trim();
  let metadata: KvItemMetadata = { overflow: true };
  try {
    const decodedMeta = aesKey
      ? await decodeEnvelope(parsedPkg.meta, aesKey)
      : parsedPkg.meta;
    if (decodedMeta && typeof decodedMeta === "object") {
      const candidate: KvItemMetadata = {
        summary: decodedMeta as Record<string, unknown>,
      };
      if (textEncoder.encode(JSON.stringify(candidate)).byteLength <= MAX_KV_META_BYTES) {
        metadata = candidate;
      }
    }
  } catch (err) {
    console.error(
      JSON.stringify({
        event: "admin_meta_decrypt_failed",
        id,
        message: err instanceof Error ? err.message : "unknown",
      }),
    );
    return jsonResponse({ error: "meta_decrypt_failed" }, 400);
  }

  await kv.put(`${KV_PREFIX}${id}`, packageJson, { metadata });
  await purgeCachesForItem(url.origin, id);

  console.log(
    JSON.stringify({
      event: "admin_publish",
      id,
      inlineMeta: Boolean(metadata.summary),
      durationMs: Date.now() - startMs,
    }),
  );

  return jsonResponse(
    {
      ok: true,
      storage: "kv",
      action: "publish",
      id,
      inlineMeta: Boolean(metadata.summary),
    },
    200,
  );
}

export default {
  async fetch(
    request: Request,
    env: WorkerEnv,
    ctx: ExecutionContext,
  ): Promise<Response> {
    const startMs = Date.now();
    const url = new URL(request.url);
    const origin = request.headers.get("Origin");
    const allowedOrigins = env.ALLOWED_ORIGINS ?? "";
    const corsHeaders = buildCorsHeaders(origin, allowedOrigins);

    if (request.method === "OPTIONS") {
      if (!isOriginAllowed(origin, allowedOrigins)) {
        return new Response(null, { status: 403 });
      }
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    // Signed admin endpoints for direct Workers KV publishing & deletion
    if (
      request.method === "POST" &&
      (url.pathname === "/admin/publish" || url.pathname === "/admin/delete")
    ) {
      return handleAdminPost(request, env, url, startMs);
    }

    if (request.method !== "GET") {
      return jsonResponse({ error: "method_not_allowed" }, 405, corsHeaders);
    }

    if (url.pathname === "/health") {
      return jsonResponse(
        {
          ok: true,
          service: "post-biyori-api",
          storage: env.CONTENT_KV ? "kv" : "gas",
        },
        200,
        corsHeaders,
      );
    }

    if (!isOriginAllowed(origin, allowedOrigins)) {
      console.log(
        JSON.stringify({
          event: "cors_rejected",
          origin,
          path: url.pathname,
        }),
      );
      return jsonResponse({ error: "origin_not_allowed" }, 403);
    }

    const rawAction =
      url.searchParams.get("action")?.trim() ||
      (url.pathname === "/item" ? "item" : "catalog");
    if (rawAction !== "catalog" && rawAction !== "item") {
      return jsonResponse({ error: "invalid_action" }, 400, corsHeaders);
    }

    const id = url.searchParams.get("id")?.trim() ?? "";
    const file = url.searchParams.get("file")?.trim() ?? "";

    if (rawAction === "item") {
      if (!id && !file) {
        return jsonResponse({ error: "missing_item_identifier" }, 400, corsHeaders);
      }
      if (id && !SAFE_ID_RE.test(id)) {
        return jsonResponse({ error: "invalid_item_id" }, 400, corsHeaders);
      }
      if (file && !SAFE_FILE_RE.test(file)) {
        return jsonResponse({ error: "invalid_item_filename" }, 400, corsHeaders);
      }
    }

    const ttlSeconds = Math.max(
      0,
      Number.parseInt(env.CACHE_TTL_SECONDS ?? "300", 10) || 300,
    );

    const cacheKey =
      rawAction === "item"
        ? makeItemCacheKey(url.origin, id, file)
        : makeCatalogCacheKey(url.origin);
    const cache = caches.default;

    if (ttlSeconds > 0) {
      const cached = await cache.match(cacheKey);
      if (cached) {
        const mergedHeaders = new Headers(cached.headers);
        for (const [k, v] of Object.entries(corsHeaders)) {
          mergedHeaders.set(k, v);
        }
        mergedHeaders.set("X-Cache", "HIT");
        console.log(
          JSON.stringify({
            event: "delivery_served",
            action: rawAction,
            cache: "HIT",
            status: cached.status,
            durationMs: Date.now() - startMs,
          }),
        );
        return new Response(cached.body, {
          status: cached.status,
          headers: mergedHeaders,
        });
      }
    }

    const aesKey = (env.AES_KEY ?? "").trim();

    try {
      let outputJson: unknown = null;
      let source = "kv";

      // 1. Primary storage: Cloudflare Workers KV (fast, private, zero Google Drive permissions)
      if (env.CONTENT_KV) {
        if (rawAction === "catalog") {
          outputJson = await loadCatalogFromKv(env.CONTENT_KV, aesKey);
        } else {
          const resolvedId = id || file.replace(/\.json$/, "");
          outputJson = await loadItemFromKv(env.CONTENT_KV, resolvedId, aesKey);
        }
      }

      // 2. Zero-downtime fallback to legacy GAS if KV has not been populated yet
      if (outputJson === null) {
        const gasUrl = (env.GAS_URL ?? "").trim();
        const hmacSecret = (env.HMAC_SECRET ?? "").trim();
        if (!gasUrl) {
          if (rawAction === "item") {
            return jsonResponse({ error: "not_found" }, 404, corsHeaders);
          }
          outputJson = {
            schemaVersion: 1,
            updatedAt: new Date().toISOString(),
            letters: [],
          };
        } else {
          source = "gas";
          const signedGasUrl = await buildSignedGasUrl({
            gasUrl,
            hmacSecret,
            action: rawAction,
            id,
            file,
          });
          const upstream = await fetch(signedGasUrl, {
            method: "GET",
            redirect: "follow",
            headers: { Accept: "application/json" },
          });
          if (!upstream.ok) {
            return jsonResponse({ error: "upstream_error" }, 502, corsHeaders);
          }
          const rawJson: unknown = await upstream.json();
          if (
            rawJson &&
            typeof rawJson === "object" &&
            "error" in rawJson &&
            (rawJson as Record<string, unknown>).error
          ) {
            const errCode = String((rawJson as Record<string, unknown>).error);
            const status = errCode === "item not found" ? 404 : 502;
            return jsonResponse(
              { error: status === 404 ? "not_found" : "upstream_error" },
              status,
              corsHeaders,
            );
          }
          outputJson =
            rawAction === "catalog"
              ? await decodeCatalogResponse(rawJson, aesKey)
              : aesKey
                ? await decodeEnvelope(rawJson, aesKey)
                : rawJson;
        }
      }

      const cacheHeaders: Record<string, string> = {
        "Cache-Control": ttlSeconds > 0 ? `public, max-age=${ttlSeconds}` : "no-store",
        "X-Storage": source,
      };

      const responseToCache = jsonResponse(outputJson, 200, cacheHeaders);
      if (ttlSeconds > 0) {
        ctx.waitUntil(cache.put(cacheKey, responseToCache.clone()));
      }

      const clientHeaders = new Headers(responseToCache.headers);
      for (const [k, v] of Object.entries(corsHeaders)) {
        clientHeaders.set(k, v);
      }
      clientHeaders.set("X-Cache", "MISS");

      console.log(
        JSON.stringify({
          event: "delivery_served",
          action: rawAction,
          source,
          cache: "MISS",
          status: 200,
          durationMs: Date.now() - startMs,
        }),
      );

      return new Response(responseToCache.body, {
        status: 200,
        headers: clientHeaders,
      });
    } catch (err) {
      console.error(
        JSON.stringify({
          event: "worker_exception",
          action: rawAction,
          message: err instanceof Error ? err.message : "unknown",
          durationMs: Date.now() - startMs,
        }),
      );
      return jsonResponse({ error: "delivery_failed" }, 502, corsHeaders);
    }
  },
} satisfies ExportedHandler<WorkerEnv>;
