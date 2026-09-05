import "server-only";

import { cache } from "react";
import { redirect } from "next/navigation";

import { ADMIN_API, parseAdminMeResponse } from "./admin-contract";
import { apiRequest } from "./api";
import { hasPermission, type Permission, type Role } from "./permissions";

export type AdminSession = {
  id: string;
  displayName: string;
  role: Role;
  permissions: readonly string[];
};

export const getCurrentAdmin = cache(async (): Promise<AdminSession | null> => {
  const result = await apiRequest<unknown>(ADMIN_API.auth.me);
  if (!result.ok) return null;
  return parseAdminMeResponse(result.data);
});

export async function requireAdmin(): Promise<AdminSession> {
  const admin = await getCurrentAdmin();
  if (!admin) redirect("/login?reason=session");
  return admin;
}

export async function requirePermission(permission: Permission): Promise<AdminSession> {
  const admin = await requireAdmin();
  if (!hasPermission(admin.permissions, permission)) redirect("/forbidden");
  return admin;
}
