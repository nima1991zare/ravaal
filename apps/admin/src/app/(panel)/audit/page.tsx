import type { Metadata } from "next";

import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "گزارش ممیزی" };

export default async function AuditPage() {
  await requirePermission("audit:read");
  return <div className="page-stack"><PageHeader eyebrow="تغییرناپذیر" title="گزارش ممیزی" description="کنشگر، هدف پوشیده، دلیل و زمان کنش‌های مدیریتی؛ بدون داده حساس یا توکن." /><section className="data-section"><h2>رخدادها</h2><ResourceView endpoint={ADMIN_API.auditEvents} columns={columns.audit} emptyTitle="رخداد ممیزی‌ای برنگشته است" /></section></div>;
}
