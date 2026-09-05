import { AdminShell } from "@/components/shell";
import { requireAdmin } from "@/lib/session";

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const admin = await requireAdmin();
  return <AdminShell admin={admin}>{children}</AdminShell>;
}
