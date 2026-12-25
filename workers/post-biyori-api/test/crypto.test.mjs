import assert from "node:assert/strict";
import crypto from "node:crypto";
import test from "node:test";

import {
  buildSignedGasUrl,
  computeGasHmacSignature,
  decodeEnvelope,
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
