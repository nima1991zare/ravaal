import type { Metadata } from "next";

import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { hasPermission } from "@/lib/permissions";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "تیکت‌های پشتیبانی" };

const form: MutationFormConfig = {
  title: "به‌روزرسانی تیکت",
  description: "فقط شناسه عملیاتی تیکت را وارد کنید. داده تشخیصی تنها در صورت رضایت کاربر در سرویس قابل دسترسی است.",
  endpoint: "/api/admin/support/tickets/{id}",
  method: "PATCH",
  submitLabel: "بررسی تغییر",
  confirmTitle: "وضعیت تیکت تغییر کند؟",
  confirmDescription: "تغییر مسئول یا وضعیت در تاریخچه تیکت و گزارش ممیزی ثبت می‌شود.",
  fields: [
    { name: "id", label: "شناسه تیکت", required: true, pattern: "[0-9a-fA-F-]{36}" },
    { name: "status", label: "وضعیت", type: "select", required: true, options: [{ value: "open", label: "باز" }, { value: "in_progress", label: "در حال بررسی" }, { value: "waiting_user", label: "منتظر کاربر" }, { value: "resolved", label: "حل‌شده" }, { value: "closed", label: "بسته" }] },
    { name: "assignedTo", label: "شناسه مسئول", pattern: "[0-9a-fA-F-]{36}" },
    { name: "reason", label: "یادداشت عملیاتی", type: "textarea", required: true, minLength: 5, maxLength: 500, hint: "شماره، متن کار یا داده حساس کاربر را وارد نکنید." },
  ],
};

export default async function TicketsPage() {
  const admin = await requirePermission("tickets:read");
  return <div className="page-stack"><PageHeader eyebrow="پاسخ‌گویی" title="تیکت‌های پشتیبانی" description="صف کار، اولویت و مسئول رسیدگی؛ داده تشخیصی فقط با رضایت معتبر." /><section className="data-section"><h2>صف تیکت‌ها</h2><ResourceView endpoint={ADMIN_API.supportTickets} columns={columns.tickets} emptyTitle="تیکت بازی وجود ندارد" /></section>{hasPermission(admin.permissions, "tickets:write") && <MutationForm config={form} />}</div>;
}
