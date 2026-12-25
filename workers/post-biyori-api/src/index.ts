import { buildSignedGasUrl, decodeCatalogResponse, decodeEnvelope } from "./crypto";

interface RuntimeSecrets {
  GAS_URL?: string;
  HMAC_SECRET?: string;
  AES_KEY?: string;
}

type WorkerEnv = Env & RuntimeSecrets;

const SAFE_ID_RE = /^[a-zA-Z0-9._-]{1,80}$/;
const SAFE_FILE_RE = /^[a-zA-Z0-9._-]{1,80}\.json$/;

function isOriginAllowed(origin: string | null, allowedConfig: string): boolean {
  if (!origin) return true; // Non-browser clients (e.g. Android/iOS native apps)
  const rules = allowedConfig
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  if (rules.length === 0) return false;

  for (const rule of rules) {
    if (rule === "*") return true;
    if (rule === origin) return true;
    // Allow wildcard port for local development (e.g. http://localhost:*)
    if (rule.endsWith(":*")) {
      const prefix = rule.slice(0, -1); // keeps trailing ":"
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

    if (request.method !== "GET") {
      return jsonResponse({ error: "method_not_allowed" }, 405, corsHeaders);
    }

    if (url.pathname === "/health") {
      return jsonResponse({ ok: true, service: "post-biyori-api" }, 200, corsHeaders);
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

    const gasUrl = (env.GAS_URL ?? "").trim();
    const hmacSecret = (env.HMAC_SECRET ?? "").trim();
    const aesKey = (env.AES_KEY ?? "").trim();
    if (!gasUrl) {
      console.error(JSON.stringify({ event: "missing_secret", secret: "GAS_URL" }));
      return jsonResponse({ error: "service_not_configured" }, 503, corsHeaders);
    }

    // Parse action compatible with existing Flutter LetterRepository & GAS relay:
    //   GET / or GET /catalog or GET /?action=catalog
    //   GET /?action=item&id=<id>&file=<file.json>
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

    // Canonical cache key ignores client-supplied ts/sig or arbitrary params.
    const cacheKeyUrl = new URL(url.origin);
    cacheKeyUrl.pathname = rawAction === "item" ? "/cache/item" : "/cache/catalog";
    if (rawAction === "item") {
      cacheKeyUrl.searchParams.set("id", id);
      cacheKeyUrl.searchParams.set("file", file);
    }
    const cacheKey = new Request(cacheKeyUrl.toString(), { method: "GET" });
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

    try {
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
        console.error(
          JSON.stringify({
            event: "upstream_http_error",
            action: rawAction,
            upstreamStatus: upstream.status,
            durationMs: Date.now() - startMs,
          }),
        );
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
        console.error(
          JSON.stringify({
            event: "upstream_payload_error",
            action: rawAction,
            error: errCode,
            durationMs: Date.now() - startMs,
          }),
        );
        return jsonResponse(
          { error: status === 404 ? "not_found" : "upstream_error" },
          status,
          corsHeaders,
        );
      }

      // Decrypt AES-256-GCM envelope(s) on the Worker when AES_KEY is configured,
      // merging v2 dynamic `packages/*.json` metas with any legacy base catalog.
      const outputJson =
        rawAction === "catalog"
          ? await decodeCatalogResponse(rawJson, aesKey)
          : aesKey
            ? await decodeEnvelope(rawJson, aesKey)
            : rawJson;

      const cacheHeaders: Record<string, string> = {
        "Cache-Control": ttlSeconds > 0 ? `public, max-age=${ttlSeconds}` : "no-store",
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
