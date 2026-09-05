import type { Permission } from "./permissions";

export type NavigationItem = {
  href: string;
  label: string;
  permission: Permission;
  icon: "dashboard" | "users" | "billing" | "settings" | "content" | "support" | "exports" | "campaigns" | "audit";
};

export const NAVIGATION: readonly NavigationItem[] = [
  { href: "/dashboard", label: "نمای کلی", permission: "analytics:read", icon: "dashboard" },
  { href: "/users", label: "کاربران", permission: "users:search", icon: "users" },
  { href: "/billing", label: "پرداخت و دسترسی", permission: "billing:read", icon: "billing" },
  { href: "/config/flags", label: "پرچم قابلیت‌ها", permission: "flags:read", icon: "settings" },
  { href: "/config/min-version", label: "حداقل نسخه", permission: "versions:read", icon: "settings" },
  { href: "/content/holidays", label: "تعطیلات", permission: "holidays:read", icon: "content" },
  { href: "/content/templates", label: "قالب‌ها", permission: "templates:read", icon: "content" },
  { href: "/support/tickets", label: "تیکت‌های پشتیبانی", permission: "tickets:read", icon: "support" },
  { href: "/exports", label: "خروجی‌ها", permission: "exports:read", icon: "exports" },
  { href: "/campaigns", label: "کمپین‌های اعلان", permission: "campaigns:read", icon: "campaigns" },
  { href: "/audit", label: "گزارش ممیزی", permission: "audit:read", icon: "audit" },
];

export const ROLE_LABELS = {
  support: "پشتیبانی",
  content: "محتوا",
  finance: "مالی",
  analyst: "تحلیل‌گر",
  owner: "مالک",
} as const;
