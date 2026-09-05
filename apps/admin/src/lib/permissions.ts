export const ROLES = ["support", "content", "finance", "analyst", "owner"] as const;
export type Role = (typeof ROLES)[number];

export const PERMISSIONS = [
  "analytics:read",
  "users:search",
  "users:read",
  "billing:read",
  "entitlements:adjust",
  "flags:read",
  "flags:write",
  "versions:read",
  "versions:write",
  "holidays:read",
  "holidays:write",
  "templates:read",
  "templates:write",
  "tickets:read",
  "tickets:write",
  "exports:read",
  "exports:write",
  "campaigns:read",
  "campaigns:write",
  "audit:read",
] as const;

export type Permission = (typeof PERMISSIONS)[number];

export function isRole(value: unknown): value is Role {
  return typeof value === "string" && ROLES.includes(value.toLowerCase() as Role);
}

export function effectivePermissions(value: readonly unknown[]): Permission[] {
  return value.filter((item): item is Permission =>
    typeof item === "string" && PERMISSIONS.includes(item as Permission));
}

export function hasPermission(granted: readonly string[], permission: Permission): boolean {
  return granted.includes(permission);
}
