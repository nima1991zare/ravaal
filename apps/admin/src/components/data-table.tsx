import Link from "next/link";

import type { JsonRecord } from "@/lib/api";

export type Column = { key: string; label: string; kind?: "date" | "number" | "boolean" | "status" | "id" };

function displayValue(value: unknown, kind: Column["kind"]): string {
  if (value === null || value === undefined || value === "") return "—";
  if (kind === "boolean" || typeof value === "boolean") return value ? "بله" : "خیر";
  if (kind === "date" && (typeof value === "string" || typeof value === "number")) {
    const date = new Date(value);
    if (!Number.isNaN(date.getTime())) return new Intl.DateTimeFormat("fa-IR", { dateStyle: "medium", timeStyle: "short" }).format(date);
  }
  if (kind === "number" && typeof value === "number") return new Intl.NumberFormat("fa-IR").format(value);
  if (Array.isArray(value)) return value.filter((item) => ["string", "number"].includes(typeof item)).join("، ") || "—";
  if (typeof value === "string" || typeof value === "number") return String(value);
  return "—";
}

export function DataTable({ records, columns, rowHref }: { records: JsonRecord[]; columns: readonly Column[]; rowHref?: (record: JsonRecord) => string | null }) {
  return (
    <div className="table-scroll" tabIndex={0} aria-label="جدول داده">
      <table>
        <thead><tr>{columns.map((column) => <th key={column.key} scope="col">{column.label}</th>)}</tr></thead>
        <tbody>
          {records.map((record, index) => {
            const href = rowHref?.(record);
            return (
              <tr key={typeof record.id === "string" ? record.id : index}>
                {columns.map((column, columnIndex) => {
                  const text = displayValue(record[column.key], column.kind);
                  return <td key={column.key} dir={column.kind === "id" ? "ltr" : undefined} className={column.kind === "status" ? "status-cell" : undefined}>{href && columnIndex === 0 ? <Link href={href}>{text}</Link> : text}</td>;
                })}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
