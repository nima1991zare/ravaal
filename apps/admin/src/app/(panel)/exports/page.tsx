import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "کارهای خروجی" };

const retryForm: MutationFormConfig = {
  title: "تلاش دوباره یک خروجی",
  description: "فقط کار ناموفق و قابل‌بازیابی را دوباره در صف قرار دهید. مجوز و مالکیت در سرویس کنترل می‌شود.",
  endpoint: "/api/admin/exports/jobs/{id}/retry",
  submitLabel: "بررسی تلاش دوباره",
  confirmTitle: "کار خروجی دوباره اجرا شود؟",
  confirmDescription: "نسخه قبلی جایگزین نمی‌شود و سرویس از ایجاد کار تکراری جلوگیری می‌کند.",
  fields: [
    { name: "id", label: "شناسه کار", required: true, pattern: "[0-9a-fA-F-]{36}" },
    { name: "reason", label: "دلیل تلاش دوباره", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function ExportsPage() {
  const admin = await requirePermission("exports:read");
  return <div className="page-stack"><PageHeader eyebrow="داده و حریم خصوصی" title="کارهای خروجی" description="وضعیت تولید، انقضا و خطای خروجی کاربران؛ بدون نمایش فایل یا نشانی امضاشده." /><section className="data-section"><h2>کارهای اخیر</h2><ResourceView endpoint={ADMIN_API.exportJobs} columns={columns.exports} emptyTitle="کار خروجی‌ای ثبت نشده است" /></section>{hasPermission(admin.permissions, "exports:write") && <MutationForm config={retryForm} />}</div>;
}
