import assert from "node:assert/strict";
import test from "node:test";

import { normalizeApiError } from "./api-errors.ts";

test("normalizes nested API errors without exposing arbitrary fields", () => {
  const error = normalizeApiError({ error: { message: "نامعتبر", code: "BAD_INPUT" }, token: "secret" }, 400);
  assert.deepEqual(error, { message: "نامعتبر", code: "BAD_INPUT", requestId: undefined });
  assert.equal(JSON.stringify(error).includes("secret"), false);
});

test("provides a useful fallback for malformed unauthorized responses", () => {
  assert.equal(normalizeApiError("gateway html", 401).message, "نشست شما معتبر نیست. دوباره وارد شوید.");
});
