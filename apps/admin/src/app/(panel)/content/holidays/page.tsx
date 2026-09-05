import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "داده تعطیلات" };

const form: MutationFormConfig = {
  title: "ثبت مجموعه تعطیلات",
  description: "مجموعه باید پیش از انتشار در سرویس اعتبارسنجی و نسخه‌بندی شود.",
  endpoint: "/api/admin/holidays/datasets",
  submitLabel: "اعتبارسنجی مجموعه",
  confirmTitle: "مجموعه تعطیلات ارسال شود؟",
  confirmDescription: "سرویس ناسازگاری تاریخ‌ها و نسخه تکراری را بررسی می‌کند؛ انتشار خودکار نیست.",
  fields: [
    { name: "year", label: "سال شمسی", type: "number", required: true, min: 1400, max: 1500 },
    { name: "version", label: "نسخه مجموعه", required: true, minLength: 1, maxLength: 32 },
    { name: "source", label: "مرجع داده", required: true, minLength: 5, maxLength: 500 },
    { name: "records", label: "رکوردهای تعطیلات (JSON)", type: "json", required: true, hint: "آرایه رکوردهای تاریخ و عنوان؛ بدون داده شخصی." },
    { name: "reason", label: "دلیل ثبت", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function HolidaysPage() {
  const admin = await requirePermission("holidays:read");
  return <div className="page-stack"><PageHeader eyebrow="تقویم شمسی" title="مجموعه‌های تعطیلات" description="نسخه‌های معتبر داده تعطیلات و وضعیت انتشار آن‌ها." /><section className="data-section"><h2>مجموعه‌ها</h2><ResourceView endpoint={ADMIN_API.holidayDatasets} columns={columns.holidays} emptyTitle="مجموعه‌ای ثبت نشده است" /></section>{hasPermission(admin.permissions, "holidays:write") && <MutationForm config={form} />}</div>;
}
