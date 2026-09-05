"use client";

import { useRouter } from "next/navigation";
import { useState, type FormEvent } from "react";

export function LoginForm({ nextPath, reason }: { nextPath?: string; reason?: string }) {
  const router = useRouter();
  const [error, setError] = useState("");
  const [pending, setPending] = useState(false);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setPending(true);
    setError("");
    const form = new FormData(event.currentTarget);

    try {
      const response = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: form.get("email"), password: form.get("password"), mfaCode: form.get("mfaCode") }),
      });
      const payload = await response.json().catch(() => null);
      if (!response.ok) {
        setError(typeof payload?.message === "string" ? payload.message : "ورود انجام نشد. دوباره تلاش کنید.");
        return;
      }

      const destination = nextPath?.startsWith("/") && !nextPath.startsWith("//") ? nextPath : "/";
      router.replace(destination);
      router.refresh();
    } catch {
      setError("ارتباط با سرویس ورود برقرار نشد.");
    } finally {
      setPending(false);
    }
  }

  return (
    <form className="auth-form" onSubmit={submit} aria-describedby={error ? "login-error" : undefined}>
      {reason === "session" && (
        <p className="notice">نشست شما پایان یافته است. دوباره وارد شوید.</p>
      )}
      {error && <p id="login-error" className="error-message" role="alert">{error}</p>}
      <div className="field">
        <label htmlFor="email">ایمیل سازمانی</label>
        <input id="email" name="email" type="email" autoComplete="username" required autoFocus dir="ltr" />
      </div>
      <div className="field">
        <label htmlFor="password">گذرواژه</label>
        <input id="password" name="password" type="password" autoComplete="current-password" minLength={12} maxLength={256} required dir="ltr" />
      </div>
      <div className="field">
        <label htmlFor="mfaCode">کد ورود دومرحله‌ای</label>
        <input id="mfaCode" name="mfaCode" type="text" inputMode="numeric" autoComplete="one-time-code" pattern="[0-9]{6}" minLength={6} maxLength={6} required dir="ltr" aria-describedby="mfa-hint" />
        <small id="mfa-hint">کد ۶ رقمی برنامه احراز هویت</small>
      </div>
      <button className="button primary-button" type="submit" disabled={pending}>
        {pending ? "در حال بررسی…" : "ورود امن"}
      </button>
    </form>
  );
}
