import type { Metadata } from "next";

import { LoginForm } from "./login-form";

export const metadata: Metadata = { title: "ورود" };

export default async function LoginPage({ searchParams }: { searchParams: Promise<{ next?: string; reason?: string }> }) {
  const { next, reason } = await searchParams;
  return (
    <main className="auth-shell">
      <section className="auth-panel" aria-labelledby="login-title">
        <div className="brand-mark" aria-hidden="true">ر</div>
        <p className="eyebrow">مرکز عملیات روال</p>
        <h1 id="login-title">ورود مدیران</h1>
        <p className="muted">دسترسی‌ها بر پایه نقش ثبت می‌شوند و همه کنش‌های حساس در گزارش ممیزی می‌آیند.</p>
        <LoginForm nextPath={next} reason={reason} />
      </section>
    </main>
  );
}
