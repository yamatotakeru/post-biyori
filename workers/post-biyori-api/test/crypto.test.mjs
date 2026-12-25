import assert from "node:assert/strict";
import crypto from "node:crypto";
import test from "node:test";

import {
  buildSignedGasUrl,
  computeGasHmacSignature,
  decodeCatalogResponse,
  decodeEnvelope,
  sha256Hex,
  verifyAdminHmacSignature,
} from "../src/crypto.ts";

test("computeGasHmacSignature matches Node HMAC-SHA256 for GAS canonical string", async () => {
  const secret = "test-hmac-secret-12345";
  const ts = 1735100000;
  const expected = crypto
    .createHmac("sha256", secret)
    .update(`${ts}:item:2026-12-25:2026-12-25.json`, "utf8")
    .digest("hex");

  const actual = await computeGasHmacSignature({
    timestampSeconds: ts,
    action: "item",
    id: "2026-12-25",
    file: "2026-12-25.json",
    hmacSecret: secret,
  });

  assert.equal(actual, expected);
});

test("buildSignedGasUrl appends action, file, ts, and valid sig", async () => {
  const signed = await buildSignedGasUrl({
    gasUrl: "https://script.google.com/macros/s/example/exec",
    hmacSecret: "secret-key",
    action: "catalog",
    timestampSeconds: 1735100000,
  });

  const url = new URL(signed);
  assert.equal(url.searchParams.get("action"), "catalog");
  assert.equal(url.searchParams.get("ts"), "1735100000");
  assert.equal(url.searchParams.get("sig")?.length, 64);
});

test("decodeEnvelope decrypts AES-256-GCM payload produced by build_catalog.py", async () => {
  const keyBytes = crypto.randomBytes(32);
  const keyB64 = keyBytes.toString("base64");
  const iv = crypto.randomBytes(12);
  const payload = {
    schemaVersion: 1,
    letters: [{ id: "2026-12-25", title: "ポスト日和" }],
  };

  const cipher = crypto.createCipheriv("aes-256-gcm", keyBytes, iv);
  const encrypted = Buffer.concat([
    cipher.update(Buffer.from(JSON.stringify(payload), "utf8")),
    cipher.final(),
  ]);
  const tag = cipher.getAuthTag();

  const envelope = {
    encrypted: true,
    alg: "AES-256-GCM",
    v: 1,
    iv: iv.toString("base64"),
    tag: tag.toString("base64"),
    data: encrypted.toString("base64"),
  };

  const decrypted = await decodeEnvelope(envelope, keyB64);
  assert.deepEqual(decrypted, payload);
});

test("decodeEnvelope passes plaintext JSON through unchanged", async () => {
  const plain = { schemaVersion: 1, letters: [] };
  const result = await decodeEnvelope(plain, "");
  assert.deepEqual(result, plain);
});

test("decodeCatalogResponse merges encrypted baseCatalog and v2 dynamicMetas sorted desc", async () => {
  const keyBytes = crypto.randomBytes(32);
  const keyB64 = keyBytes.toString("base64");

  function seal(obj) {
    const iv = crypto.randomBytes(12);
    const cipher = crypto.createCipheriv("aes-256-gcm", keyBytes, iv);
    const enc = Buffer.concat([
      cipher.update(Buffer.from(JSON.stringify(obj), "utf8")),
      cipher.final(),
    ]);
    return {
      encrypted: true,
      alg: "AES-256-GCM",
      v: 1,
      iv: iv.toString("base64"),
      tag: cipher.getAuthTag().toString("base64"),
      data: enc.toString("base64"),
    };
  }

  const v2Payload = {
    schemaVersion: 2,
    updatedAt: "2026-12-26T00:00:00.000Z",
    baseCatalog: seal({
      schemaVersion: 1,
      letters: [
        { id: "2026-12-24", date: "2026-12-24", title: "Old Title" },
        { id: "2026-12-25", date: "2026-12-25", title: "Base Day" },
      ],
    }),
    dynamicMetas: [
      seal({ id: "2026-12-26", date: "2026-12-26", title: "New Append Item", itemFile: "2026-12-26.json" }),
      seal({ id: "2026-12-24", date: "2026-12-24", title: "Overridden Title", itemFile: "2026-12-24.json" }),
    ],
  };

  const merged = await decodeCatalogResponse(v2Payload, keyB64);
  assert.equal(merged.schemaVersion, 1);
  assert.deepEqual(
    merged.letters.map((l) => [l.id, l.title]),
    [
      ["2026-12-26", "New Append Item"],
      ["2026-12-25", "Base Day"],
      ["2026-12-24", "Overridden Title"],
    ],
  );
});

test("verifyAdminHmacSignature accepts valid publish signature and rejects tampering/expiry", async () => {
  const adminSecret = "admin-secret-hex-99999";
  const ts = 1735100000;
  const payload = JSON.stringify({ v: 2, id: "2026-12-25-b" });
  const payloadHash = await sha256Hex(payload);
  const sig = crypto
    .createHmac("sha256", adminSecret)
    .update(`${ts}:publish:2026-12-25-b:${payloadHash}`, "utf8")
    .digest("hex");

  assert.equal(
    await verifyAdminHmacSignature({
      timestampSeconds: ts,
      action: "publish",
      id: "2026-12-25-b",
      payloadHash,
      signatureHex: sig,
      adminSecret,
      nowSeconds: ts + 10,
    }),
    true,
  );

  // Expired (> 5 min)
  assert.equal(
    await verifyAdminHmacSignature({
      timestampSeconds: ts,
      action: "publish",
      id: "2026-12-25-b",
      payloadHash,
      signatureHex: sig,
      adminSecret,
      nowSeconds: ts + 400,
    }),
    false,
  );

  // Tampered payload hash
  assert.equal(
    await verifyAdminHmacSignature({
      timestampSeconds: ts,
      action: "publish",
      id: "2026-12-25-b",
      payloadHash: "0".repeat(64),
      signatureHex: sig,
      adminSecret,
      nowSeconds: ts + 10,
    }),
    false,
  );
});
