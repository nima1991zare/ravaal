import type { Metadata } from "next";

import { PageHeader } from "@/components/page";
import { ResourceView } from "@/components/resource-view";
import { ADMIN_API } from "@/lib/admin-contract";
import { columns } from "@/lib/resources";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "پرداخت و دسترسی" };

export default async function BillingPage() {
  await requirePermission("billing:read");
  return <div className="page-stack"><PageHeader eyebrow="پایش مالی" title="خطاهای پرداخت" description="رخدادهای واقعی تأیید، مصرف و بازیابی خرید؛ بدون نمایش توکن یا شناسه سفارش کامل." /><section className="data-section"><h2>رخدادهای نیازمند بررسی</h2><ResourceView endpoint={ADMIN_API.billingFailures} columns={columns.billing} emptyTitle="خطای پرداختی گزارش نشده است" /></section></div>;
}
