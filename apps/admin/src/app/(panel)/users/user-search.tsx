"use client";

import { useState, type FormEvent } from "react";

import { DataTable } from "@/components/data-table";
import { EmptyState } from "@/components/page";
import type { JsonRecord } from "@/lib/api";

const userColumns = [
  { key: "id", label: "شناسه کاربر", kind: "id" as const },
  { key: "identifierMasked", label: "شناسه پوشیده" },
  { key: "phoneMasked", label: "شماره پوشیده" },
  { key: "status", label: "وضعیت", kind: "status" as const },
  { key: "premiumStatus", label: "پریمیوم", kind: "status" as const },
  { key: "lastActiveAt", label: "آخرین فعالیت", kind: "date" as const },
];

export function UserSearch() {
  const [records, setRecords] = useState<JsonRecord[] | null>(null);
  const [pending, setPending] = useState(false);
  const [error, setError] = useState("");

  async function search(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setPending(true);
    setError("");
    const query = String(new FormData(event.currentTarget).get("query") || "");
    try {
      const response = await fetch("/api/admin/users/search", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ query }),
      });
      const payload = await response.json().catch(() => null);
      if (!response.ok) {
        setError(typeof payload?.message === "string" ? payload.message : "جست‌وجو انجام نشد.");
        setRecords(null);
      } else {
        setRecords(Array.isArray(payload?.items) ? payload.items : []);
      }
    } catch {
      setError("ارتباط با سرویس جست‌وجو برقرار نشد.");
    } finally {
      setPending(false);
    }
  }

  return (
    <section className="data-section search-section" aria-labelledby="search-title">
      <h2 id="search-title">جست‌وجوی پوشیده</h2>
      <form className="search-form" onSubmit={search}>
        <div className="field">
          <label htmlFor="user-query">شناسه، ایمیل یا شماره کاربر</label>
          <input id="user-query" name="query" minLength={3} maxLength={128} required autoComplete="off" dir="ltr" aria-describedby="search-hint" />
          <small id="search-hint">عبارت در نشانی صفحه ذخیره نمی‌شود و سرویس فقط مقادیر پوشیده برمی‌گرداند.</small>
        </div>
        <button className="button primary-button" type="submit" disabled={pending}>{pending ? "در حال جست‌وجو…" : "جست‌وجو"}</button>
      </form>
      {error && <p className="error-message" role="alert">{error}</p>}
      {records && (records.length ? <DataTable records={records} columns={userColumns} rowHref={(record) => typeof record.id === "string" ? `/users/${encodeURIComponent(record.id)}` : null} /> : <EmptyState title="کاربری پیدا نشد" description="عبارت را بررسی کنید؛ نتیجه‌ها همیشه به‌صورت پوشیده نمایش داده می‌شوند." />)}
    </section>
  );
}
