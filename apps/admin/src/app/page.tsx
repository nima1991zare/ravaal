import { redirect } from "next/navigation";

import { NAVIGATION } from "@/lib/navigation";
import { hasPermission } from "@/lib/permissions";
import { requireAdmin } from "@/lib/session";

export default async function Home() {
  const admin = await requireAdmin();
  const firstRoute = NAVIGATION.find((item) => hasPermission(admin.permissions, item.permission));
  redirect(firstRoute?.href || "/forbidden");
}
