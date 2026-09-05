import type { Metadata } from "next";

import { DataTable } from "@/components/data-table";
import { MutationForm, type MutationFormConfig } from "@/components/mutation-form";
import { EmptyState, ErrorState, PageHeader } from "@/components/page";
import { ADMIN_API } from "@/lib/admin-contract";
import { apiRequest, isRecord, recordsFrom } from "@/lib/api";
import { hasPermission } from "@/lib/permissions";
import { requirePermission } from "@/lib/session";

export const metadata: Metadata = { title: "پرونده کاربر" };

const purchaseColumns = [
  { key: "id", label: "شناسه خرید", kind: "id" as const },
  { key: "provider", label: "ارائه‌دهنده" },
  { key: "productId", label: "محصول", kind: "id" as const },
  { key: "state", label: "وضعیت", kind: "status" as const },
  { key: "consumptionState", label: "مصرف", kind: "status" as const },
  { key: "verifiedAt", label: "زمان تأیید", kind: "date" as const },
  { key: "createdAt", label: "زمان ثبت", kind: "date" as const },
];

const entitlementColumns = [
  { key: "id", label: "شناسه دفتر", kind: "id" as const },
  { key: "productId", label: "محصول", kind: "id" as const },
  { key: "kind", label: "نوع رویداد", kind: "status" as const },
  { key: "sourcePurchaseId", label: "خرید مرجع", kind: "id" as const },
  { key: "startsAt", label: "شروع", kind: "date" as const },
  { key: "endsAt", label: "پایان", kind: "date" as const },
  { key: "reason", label: "دلیل" },
  { key: "createdAt", label: "زمان ثبت", kind: "date" as const },
];

function Timeline({ title, result, columns }: { title: string; result: Awaited<ReturnType<typeof apiRequest<unknown>>>; columns: typeof purchaseColumns | typeof entitlementColumns }) {
  if (!result.ok) return <section className="data-section"><h2>{title}</h2><ErrorState {...result.error} /></section>;
  const records = recordsFrom(result.data);
  return <section className="data-section"><h2>{title}</h2>{records.length ? <DataTable records={records} columns={columns} /> : <EmptyState />}</section>;
}

export default async function UserPage({ params }: { params: Promise<{ id: string }> }) {
  const admin = await requirePermission("users:read");
  const { id } = await params;
  const safeId = encodeURIComponent(id);
  const [profile, purchases, entitlements] = await Promise.all([
    apiRequest<unknown>(ADMIN_API.user(id)),
    apiRequest<unknown>(ADMIN_API.userPurchases(id)),
    apiRequest<unknown>(ADMIN_API.userEntitlements(id)),
  ]);

  const adjustment: MutationFormConfig = {
    title: "اصلاح دستی دسترسی",
    description: "این کنش یک ورودی جدید به دفتر تغییرناپذیر دسترسی اضافه می‌کند و سابقه قبلی را ویرایش نمی‌کند.",
    endpoint: `/api/admin/users/${safeId}/entitlements/adjust`,
    submitLabel: "بررسی اصلاح",
    confirmTitle: "اصلاح دسترسی ثبت شود؟",
    confirmDescription: "این کنش مالی ممیزی می‌شود و ممکن است طبق آستانه سرویس به تأیید دوم نیاز داشته باشد.",
    fields: [
      { name: "action", label: "نوع اصلاح", type: "select", required: true, options: [{ value: "grant", label: "اعطا" }, { value: "revoke", label: "لغو" }] },
      { name: "days", label: "تعداد روز", type: "number", required: true, min: 1, max: 365 },
      { name: "reason", label: "دلیل مستند", type: "textarea", required: true, minLength: 5, maxLength: 500, hint: "دلیل در گزارش ممیزی ثبت می‌شود؛ داده حساس وارد نکنید." },
    ],
  };

  const profileData = profile.ok && isRecord(profile.data) ? (isRecord(profile.data.data) ? profile.data.data : profile.data) : null;
  return (
    <div className="page-stack">
      <PageHeader eyebrow="پرونده پوشیده" title="خط زمانی کاربر" description={`شناسه عملیاتی: ${id}`} />
      {!profile.ok ? <ErrorState {...profile.error} /> : profileData ? (
        <dl className="summary-list">
          <div><dt>شناسه پوشیده</dt><dd>{String(profileData.identifierMasked ?? profileData.phoneMasked ?? "—")}</dd></div>
          <div><dt>وضعیت حساب</dt><dd>{String(profileData.status ?? "—")}</dd></div>
          <div><dt>وضعیت پریمیوم</dt><dd>{String(profileData.premiumStatus ?? "—")}</dd></div>
          <div><dt>پایان دسترسی</dt><dd>{typeof profileData.entitlementEndsAt === "string" ? new Intl.DateTimeFormat("fa-IR", { dateStyle: "long", timeStyle: "short" }).format(new Date(profileData.entitlementEndsAt)) : "—"}</dd></div>
        </dl>
      ) : <EmptyState />}
      <Timeline title="خریدها" result={purchases} columns={purchaseColumns} />
      <Timeline title="دفتر دسترسی" result={entitlements} columns={entitlementColumns} />
      {hasPermission(admin.permissions, "entitlements:adjust") && <MutationForm config={adjustment} />}
    </div>
  );
}
