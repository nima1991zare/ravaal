import type { Metadata } from "next";

import { PageHeader } from "@/components/page";
import { requirePermission } from "@/lib/session";
import { UserSearch } from "./user-search";

export const metadata: Metadata = { title: "کاربران" };

export default async function UsersPage() {
  await requirePermission("users:search");
  return <div className="page-stack"><PageHeader eyebrow="حریم خصوصی" title="کاربران" description="جست‌وجوی عملیاتی بدون نمایش شماره، ایمیل یا داده حساس کامل." /><UserSearch /></div>;
}
