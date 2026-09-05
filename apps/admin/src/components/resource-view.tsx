import { apiRequest, recordsFrom } from "@/lib/api";
import { DataTable, type Column } from "./data-table";
import { EmptyState, ErrorState } from "./page";

export async function ResourceView({ endpoint, columns, emptyTitle, rowHref }: { endpoint: string; columns: readonly Column[]; emptyTitle?: string; rowHref?: (record: Record<string, unknown>) => string | null }) {
  const result = await apiRequest<unknown>(endpoint);
  if (!result.ok) return <ErrorState {...result.error} />;
  const records = recordsFrom(result.data);
  if (!records.length) return <EmptyState title={emptyTitle} />;
  return <DataTable records={records} columns={columns} rowHref={rowHref} />;
}
