import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "قالب‌ها" };

const form: MutationFormConfig = {
  title: "ساخت پیش‌نویس قالب",
  description: "قالب تازه در حالت پیش‌نویس ثبت می‌شود و سرویس قواعد محتوا را کنترل می‌کند.",
  endpoint: "/api/admin/templates",
  submitLabel: "بررسی پیش‌نویس",
  confirmTitle: "پیش‌نویس قالب ثبت شود؟",
  confirmDescription: "این کنش قالب را منتشر نمی‌کند و فقط یک نسخه قابل بازبینی می‌سازد.",
  fields: [
    { name: "title", label: "عنوان فارسی", required: true, minLength: 2, maxLength: 200 },
    { name: "category", label: "دسته", required: true, minLength: 2, maxLength: 64 },
    { name: "content", label: "محتوای قالب", type: "textarea", required: true, minLength: 2, maxLength: 20000 },
    { name: "locale", label: "زبان", minLength: 2, maxLength: 5, pattern: "[a-z]{2}(-[A-Z]{2})?", hint: "در صورت خالی بودن، سرویس fa-IR را اعمال می‌کند." },
    { name: "premium", label: "ویژه پریمیوم", type: "checkbox" },
    { name: "reason", label: "دلیل ایجاد", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function TemplatesPage() {
  const admin = await requirePermission("templates:read");
  return <div className="page-stack"><PageHeader eyebrow="محتوای قابل بازبینی" title="قالب‌ها" description="نسخه‌ها و وضعیت انتشار قالب‌های محصول." /><section className="data-section"><h2>قالب‌های ثبت‌شده</h2><ResourceView endpoint={ADMIN_API.templates} columns={columns.templates} emptyTitle="قالبی ثبت نشده است" /></section>{hasPermission(admin.permissions, "templates:write") && <MutationForm config={form} />}</div>;
}
