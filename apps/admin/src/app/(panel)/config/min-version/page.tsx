import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "حداقل نسخه" };

const form: MutationFormConfig = {
  title: "به‌روزرسانی سیاست نسخه",
  description: "نسخه اجباری را فقط برای رفع ناسازگاری یا ریسک مستند تغییر دهید.",
  endpoint: "/api/admin/config/minimum-versions",
  submitLabel: "بررسی سیاست",
  confirmTitle: "سیاست نسخه ثبت شود؟",
  confirmDescription: "ممکن است دسترسی نسخه‌های قدیمی محدود شود. زمان و دلیل را دوباره بررسی کنید.",
  fields: [
    { name: "platform", label: "سکو", type: "select", required: true, options: [{ value: "android", label: "اندروید" }, { value: "ios", label: "iOS" }, { value: "web", label: "وب" }] },
    { name: "channel", label: "کانال", type: "select", required: true, options: [{ value: "production", label: "تولید" }, { value: "beta", label: "بتا" }] },
    { name: "minimumVersion", label: "حداقل نسخه", required: true, pattern: "[0-9]+\\.[0-9]+\\.[0-9]+" },
    { name: "recommendedVersion", label: "نسخه پیشنهادی", required: true, pattern: "[0-9]+\\.[0-9]+\\.[0-9]+" },
    { name: "forceAfter", label: "اجبار پس از", type: "datetime-local" },
    { name: "reason", label: "دلیل تغییر", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function MinimumVersionPage() {
  const admin = await requirePermission("versions:read");
  return <div className="page-stack"><PageHeader eyebrow="سیاست انتشار" title="حداقل نسخه" description="حداقل و نسخه پیشنهادی هر کانال انتشار." /><section className="data-section"><h2>سیاست جاری</h2><ResourceView endpoint={ADMIN_API.minimumVersions} columns={columns.versions} emptyTitle="سیاست نسخه‌ای ثبت نشده است" /></section>{hasPermission(admin.permissions, "versions:write") && <MutationForm config={form} />}</div>;
}
