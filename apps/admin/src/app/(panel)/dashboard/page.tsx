import type { Metadata } from "next";

import { DataTable, type Column } from "@/components/data-table";
import { EmptyState, ErrorState, PageHeader } from "@/components/page";
import { ADMIN_API } from "@/lib/admin-contract";
import { apiRequest, isRecord, recordsFrom, type JsonRecord } from "@/lib/api";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "نمای کلی" };

const metricDefinitions: readonly { key: string; title: string; columns: readonly Column[] }[] = [
  { key: "active-users", title: "کاربران فعال", columns: [{ key: "period", label: "بازه" }, { key: "activeUsers", label: "کاربران فعال", kind: "number" }, { key: "previousPeriod", label: "بازه پیشین", kind: "number" }, { key: "changePercent", label: "تغییر درصدی", kind: "number" }] },
  { key: "retention", title: "ماندگاری", columns: [{ key: "cohort", label: "گروه" }, { key: "eligibleUsers", label: "کاربران واجد", kind: "number" }, { key: "retainedUsers", label: "مانده", kind: "number" }, { key: "rate", label: "نرخ", kind: "number" }] },
  { key: "purchases", title: "خریدها", columns: [{ key: "period", label: "بازه" }, { key: "count", label: "تعداد", kind: "number" }, { key: "verifiedCount", label: "تأییدشده", kind: "number" }, { key: "amountRial", label: "مبلغ (ریال)", kind: "number" }] },
  { key: "premium", title: "دسترسی پریمیوم", columns: [{ key: "period", label: "بازه" }, { key: "active", label: "فعال", kind: "number" }, { key: "granted", label: "اعطاشده", kind: "number" }, { key: "revoked", label: "لغوشده", kind: "number" }] },
  { key: "expiry", title: "انقضا", columns: [{ key: "window", label: "پنجره" }, { key: "expiring", label: "در آستانه انقضا", kind: "number" }, { key: "expired", label: "منقضی", kind: "number" }] },
  { key: "refunds", title: "بازپرداخت‌ها", columns: [{ key: "period", label: "بازه" }, { key: "count", label: "تعداد", kind: "number" }, { key: "amountRial", label: "مبلغ (ریال)", kind: "number" }, { key: "pendingReview", label: "نیازمند بررسی", kind: "number" }] },
];

function metricRecords(payload: unknown): JsonRecord[] {
  const records = recordsFrom(payload);
  if (records.length) return records;
  if (isRecord(payload)) {
    if (isRecord(payload.data)) return [payload.data];
    return [payload];
  }
  return [];
}

export default async function DashboardPage({ searchParams }: { searchParams: Promise<{ range?: string }> }) {
  await requirePermission("analytics:read");
  const requestedRange = (await searchParams).range;
  const range: string = requestedRange && ["7d", "30d", "90d"].includes(requestedRange) ? requestedRange : "30d";
  const results = await Promise.all(metricDefinitions.map((metric) => apiRequest<unknown>(ADMIN_API.analytics(metric.key, range))));

  return (
    <div className="page-stack">
      <PageHeader eyebrow="داده زنده سرویس" title="نمای کلی عملیات" description="تصویر عملیاتی خرید، دسترسی و رفتار کاربران؛ بدون برآورد یا داده ساختگی." actions={
        <form className="range-form" method="get"><label htmlFor="range">بازه</label><select id="range" name="range" defaultValue={range}><option value="7d">۷ روز</option><option value="30d">۳۰ روز</option><option value="90d">۹۰ روز</option></select><button className="button secondary-button" type="submit">اعمال</button></form>
      } />
      <div className="metric-grid">
        {metricDefinitions.map((metric, index) => {
          const result = results[index];
          return <section className="data-section" key={metric.key}><h2>{metric.title}</h2>{!result.ok ? <ErrorState {...result.error} /> : metricRecords(result.data).length ? <DataTable records={metricRecords(result.data)} columns={metric.columns} /> : <EmptyState />}</section>;
        })}
      </div>
    </div>
  );
}
