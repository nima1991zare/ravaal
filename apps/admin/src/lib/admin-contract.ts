import { effectivePermissions, isRole, type Role } from "./permissions.ts";

export const ADMIN_API_PREFIX = "/v1/admin";

export const ADMIN_API = {
  auth: {
    login: `${ADMIN_API_PREFIX}/auth/login`,
    me: `${ADMIN_API_PREFIX}/auth/me`,
    logout: `${ADMIN_API_PREFIX}/auth/logout`,
  },
  analytics: (key: string, range: string) => `${ADMIN_API_PREFIX}/analytics/${encodeURIComponent(key)}?range=${encodeURIComponent(range)}`,
  userSearch: `${ADMIN_API_PREFIX}/users/search`,
  user: (id: string) => `${ADMIN_API_PREFIX}/users/${encodeURIComponent(id)}`,
  userPurchases: (id: string) => `${ADMIN_API_PREFIX}/users/${encodeURIComponent(id)}/purchases`,
  userEntitlements: (id: string) => `${ADMIN_API_PREFIX}/users/${encodeURIComponent(id)}/entitlements`,
  userEntitlementAdjustment: (id: string) => `${ADMIN_API_PREFIX}/users/${encodeURIComponent(id)}/entitlements/adjust`,
  billingFailures: `${ADMIN_API_PREFIX}/billing/failures`,
  featureFlags: `${ADMIN_API_PREFIX}/config/feature-flags`,
  minimumVersions: `${ADMIN_API_PREFIX}/config/minimum-versions`,
  holidayDatasets: `${ADMIN_API_PREFIX}/holidays/datasets`,
  templates: `${ADMIN_API_PREFIX}/templates`,
  supportTickets: `${ADMIN_API_PREFIX}/support/tickets`,
  supportTicket: (id: string) => `${ADMIN_API_PREFIX}/support/tickets/${encodeURIComponent(id)}`,
  exportJobs: `${ADMIN_API_PREFIX}/exports/jobs`,
  exportRetry: (id: string) => `${ADMIN_API_PREFIX}/exports/jobs/${encodeURIComponent(id)}/retry`,
  campaigns: `${ADMIN_API_PREFIX}/campaigns`,
  auditEvents: `${ADMIN_API_PREFIX}/audit/events`,
} as const;

export type AdminLoginResponse = { accessToken: string; expiresIn: number };
export type AdminMeResponse = {
  id: string;
  displayName: string;
  role: Role;
  permissions: readonly string[];
};

function record(value: unknown): Record<string, unknown> | null {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

export function parseAdminLoginResponse(value: unknown): AdminLoginResponse | null {
  const data = record(value);
  if (
    !data ||
    typeof data.accessToken !== "string" ||
    data.accessToken.length < 16 ||
    !Number.isInteger(data.expiresIn) ||
    (data.expiresIn as number) < 300 ||
    (data.expiresIn as number) > 28_800
  ) return null;
  return { accessToken: data.accessToken, expiresIn: data.expiresIn as number };
}

export function parseAdminMeResponse(value: unknown): AdminMeResponse | null {
  const data = record(value);
  if (
    !data ||
    typeof data.id !== "string" ||
    typeof data.displayName !== "string" ||
    !isRole(data.role) ||
    !Array.isArray(data.permissions)
  ) return null;
  return {
    id: data.id,
    displayName: data.displayName,
    role: data.role.toLowerCase() as Role,
    permissions: effectivePermissions(data.permissions),
  };
}

export function isIdempotencyKey(value: string | null): value is string {
  return value !== null && /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

const MUTATIONS: readonly { method: string; path: RegExp }[] = [
  { method: "POST", path: /^users\/[^/]+\/entitlements\/adjust$/ },
  { method: "POST", path: /^config\/feature-flags$/ },
  { method: "POST", path: /^config\/minimum-versions$/ },
  { method: "POST", path: /^holidays\/datasets$/ },
  { method: "POST", path: /^templates$/ },
  { method: "PATCH", path: /^support\/tickets\/[^/]+$/ },
  { method: "POST", path: /^exports\/jobs\/[^/]+\/retry$/ },
  { method: "POST", path: /^campaigns$/ },
];

export function isAllowedAdminMutation(method: string, path: string): boolean {
  return MUTATIONS.some((mutation) => mutation.method === method && mutation.path.test(path));
}
