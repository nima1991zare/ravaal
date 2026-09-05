import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "کمپین‌های اعلان" };

const form: MutationFormConfig = {
  title: "ساخت پیش‌نویس کمپین",
  description: "مخاطب، متن فارسی و زمان‌بندی را ثبت کنید. پیش‌نویس به‌تنهایی ارسال نمی‌شود.",
  endpoint: "/api/admin/campaigns",
  submitLabel: "بررسی پیش‌نویس",
  confirmTitle: "پیش‌نویس کمپین ثبت شود؟",
  confirmDescription: "ارسال فقط پس از کنترل رضایت جاری هر کاربر و تأیید نهایی سرویس ممکن است.",
  consentRequired: true,
  fields: [
    { name: "name", label: "نام داخلی", required: true, minLength: 2, maxLength: 100 },
    { name: "audienceRule", label: "قاعده مخاطب (JSON)", type: "json", required: true },
    { name: "title", label: "عنوان اعلان", required: true, minLength: 2, maxLength: 200 },
    { name: "body", label: "متن اعلان", type: "textarea", required: true, minLength: 2, maxLength: 2000 },
    { name: "scheduledAt", label: "زمان ارسال", type: "datetime-local", required: true },
    { name: "reason", label: "هدف و دلیل کمپین", type: "textarea", required: true, minLength: 5, maxLength: 500 },
  ],
};

export default async function CampaignsPage() {
  const admin = await requirePermission("campaigns:read");
  return <div className="page-stack"><PageHeader eyebrow="رضایت‌محور" title="کمپین‌های اعلان" description="پیش‌نویس، زمان‌بندی و وضعیت ارسال اعلان فقط برای کاربران رضایت‌داده." /><section className="data-section"><h2>کمپین‌ها</h2><ResourceView endpoint={ADMIN_API.campaigns} columns={columns.campaigns} emptyTitle="کمپینی ثبت نشده است" /></section>{hasPermission(admin.permissions, "campaigns:write") && <MutationForm config={form} />}</div>;
}
