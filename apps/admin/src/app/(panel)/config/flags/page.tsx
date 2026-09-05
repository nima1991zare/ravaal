import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "پرچم قابلیت‌ها" };

const form: MutationFormConfig = {
  title: "ثبت تنظیم پرچم",
  description: "کلید ناشناخته در برنامه خاموش می‌ماند. کنترل امنیت و پرداخت مستقل از پرچم و در سرویس انجام می‌شود.",
  endpoint: "/api/admin/config/feature-flags",
  submitLabel: "بررسی تغییر",
  confirmTitle: "تنظیم پرچم تغییر کند؟",
  confirmDescription: "تغییر دامنه انتشار قابلیت را عوض می‌کند و در گزارش ممیزی ثبت خواهد شد.",
  fields: [
    { name: "key", label: "کلید پرچم", required: true, minLength: 3, maxLength: 64, pattern: "[a-z][a-z0-9_.-]{2,63}" },
    { name: "environment", label: "محیط", type: "select", required: true, options: [{ value: "development", label: "توسعه" }, { value: "staging", label: "آزمایشی" }, { value: "production", label: "تولید" }] },
    { name: "enabled", label: "پرچم فعال است", type: "checkbox" },
    { name: "enabledPercentage", label: "درصد فعال‌سازی", type: "number", required: true, min: 0, max: 100 },
    { name: "minimumVersion", label: "کمینه نسخه", maxLength: 32 },
    { name: "maximumVersion", label: "بیشینه نسخه", maxLength: 32 },
    { name: "entitlementRequired", label: "نیازمند دسترسی پریمیوم", type: "checkbox" },
    { name: "killSwitch", label: "توقف اضطراری", type: "checkbox" },
    { name: "reason", label: "دلیل تغییر", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function FlagsPage() {
  const admin = await requirePermission("flags:read");
  return <div className="page-stack"><PageHeader eyebrow="انتشار کنترل‌شده" title="پرچم قابلیت‌ها" description="وضعیت انتشار، محدودیت نسخه و کلید توقف قابلیت‌ها." /><section className="data-section"><h2>تنظیمات جاری</h2><ResourceView endpoint={ADMIN_API.featureFlags} columns={columns.flags} emptyTitle="پرچمی تعریف نشده است" /></section>{hasPermission(admin.permissions, "flags:write") && <MutationForm config={form} />}</div>;
}
