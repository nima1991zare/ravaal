import assert from "node:assert/strict";
import test from "node:test";

import {
  ADMIN_API,
  ADMIN_API_PREFIX,
  isAllowedAdminMutation,
  isIdempotencyKey,
  parseAdminLoginResponse,
  parseAdminMeResponse,
} from "./admin-contract.ts";

test("all static admin endpoints use the canonical v1 prefix", () => {
  const endpoints = [
    ...Object.values(ADMIN_API.auth),
    ADMIN_API.userSearch,
    ADMIN_API.billingFailures,
    ADMIN_API.featureFlags,
    ADMIN_API.minimumVersions,
    ADMIN_API.holidayDatasets,
    ADMIN_API.templates,
    ADMIN_API.supportTickets,
    ADMIN_API.exportJobs,
    ADMIN_API.campaigns,
    ADMIN_API.auditEvents,
  ];
  assert.equal(endpoints.every((endpoint) => endpoint.startsWith(`${ADMIN_API_PREFIX}/`)), true);
  assert.equal(ADMIN_API.userEntitlementAdjustment("00000000-0000-4000-8000-000000000000"), "/v1/admin/users/00000000-0000-4000-8000-000000000000/entitlements/adjust");
});

test("login accepts only the canonical token and expiry fields", () => {
  assert.deepEqual(parseAdminLoginResponse({ accessToken: "a".repeat(32), expiresIn: 3600 }), { accessToken: "a".repeat(32), expiresIn: 3600 });
  assert.equal(parseAdminLoginResponse({ token: "a".repeat(32), expiresIn: 3600 }), null);
  assert.equal(parseAdminLoginResponse({ accessToken: "a".repeat(32), expiresAt: 3600 }), null);
});

test("me uses explicit effective permissions and drops unknown grants", () => {
  assert.deepEqual(parseAdminMeResponse({ id: "admin", displayName: "Admin", role: "support", permissions: ["tickets:read", "flags:write", "unknown:write"] })?.permissions, ["tickets:read", "flags:write"]);
  assert.deepEqual(parseAdminMeResponse({ id: "admin", displayName: "Admin", role: "owner", permissions: [] })?.permissions, []);
  assert.equal(parseAdminMeResponse({ id: "admin", displayName: "Admin", role: "owner" }), null);
});

test("idempotency keys must be random UUID v4 values", () => {
  assert.equal(isIdempotencyKey("53da1b8e-a076-4a4e-9097-85163b8ce5af"), true);
  assert.equal(isIdempotencyKey("00000000-0000-0000-0000-000000000000"), false);
});

test("BFF methods match the controller decorators", () => {
  assert.equal(isAllowedAdminMutation("POST", "config/feature-flags"), true);
  assert.equal(isAllowedAdminMutation("PATCH", "support/tickets/00000000-0000-4000-8000-000000000000"), true);
  assert.equal(isAllowedAdminMutation("POST", "exports/jobs/00000000-0000-4000-8000-000000000000/retry"), true);
  assert.equal(isAllowedAdminMutation("PUT", "config/feature-flags"), false);
  assert.equal(isAllowedAdminMutation("POST", "support/tickets/00000000-0000-4000-8000-000000000000"), false);
});
