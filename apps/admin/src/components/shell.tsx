import Link from "next/link";

import { hasPermission } from "@/lib/permissions";
import { NAVIGATION, ROLE_LABELS } from "@/lib/navigation";
import type { AdminSession } from "@/lib/session";
import { LogoutButton, Navigation } from "./navigation";

export function AdminShell({ admin, children }: { admin: AdminSession; children: React.ReactNode }) {
  const items = NAVIGATION.filter((item) => hasPermission(admin.permissions, item.permission));

  return (
    <div className="admin-shell">
      <a className="skip-link" href="#main-content">پرش به محتوای اصلی</a>
      <aside className="sidebar">
        <Link className="brand" href={items[0]?.href || "/forbidden"} aria-label="مدیریت روال">
          <span className="brand-mark" aria-hidden="true">ر</span>
          <span><strong>روال</strong><small>مرکز عملیات</small></span>
        </Link>
        <Navigation items={items} />
        <div className="admin-profile">
          <span className="status-dot" aria-hidden="true" />
          <span className="profile-copy"><strong>{admin.displayName}</strong><small>{ROLE_LABELS[admin.role]}</small></span>
          <LogoutButton />
        </div>
      </aside>
      <main id="main-content" className="main-content" tabIndex={-1}>{children}</main>
    </div>
  );
}
