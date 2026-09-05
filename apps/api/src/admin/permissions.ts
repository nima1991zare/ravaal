import { SetMetadata } from '@nestjs/common';

export const ADMIN_PERMISSIONS = [
  'analytics:read',
  'users:search',
  'users:read',
  'billing:read',
  'entitlements:adjust',
  'flags:read',
  'flags:write',
  'versions:read',
  'versions:write',
  'holidays:read',
  'holidays:write',
  'templates:read',
  'templates:write',
  'tickets:read',
  'tickets:write',
  'exports:read',
  'exports:write',
  'campaigns:read',
  'campaigns:write',
  'audit:read',
] as const;

export type AdminPermission = (typeof ADMIN_PERMISSIONS)[number];
export type AdminRole = 'support' | 'content' | 'finance' | 'analyst' | 'owner';

export const ROLE_PERMISSIONS: Record<AdminRole, readonly AdminPermission[]> = {
  support: [
    'users:search',
    'users:read',
    'billing:read',
    'tickets:read',
    'tickets:write',
    'exports:read',
  ],
  content: [
    'flags:read',
    'versions:read',
    'holidays:read',
    'holidays:write',
    'templates:read',
    'templates:write',
    'campaigns:read',
    'campaigns:write',
  ],
  finance: [
    'analytics:read',
    'users:search',
    'users:read',
    'billing:read',
    'entitlements:adjust',
    'exports:read',
    'audit:read',
  ],
  analyst: [
    'analytics:read',
    'billing:read',
    'flags:read',
    'versions:read',
    'exports:read',
    'campaigns:read',
    'audit:read',
  ],
  owner: ADMIN_PERMISSIONS,
};

export const AdminPermissionRequired = (permission: AdminPermission) =>
  SetMetadata('adminPermission', permission);

export function effectivePermissions(
  roles: readonly string[],
): AdminPermission[] {
  const result = new Set<AdminPermission>();
  for (const role of roles) {
    for (const permission of ROLE_PERMISSIONS[role as AdminRole] ?? [])
      result.add(permission);
  }
  return [...result];
}
