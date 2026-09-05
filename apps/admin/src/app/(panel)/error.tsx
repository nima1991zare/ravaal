"use client";

export default function ErrorPage({ reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <div className="state-box error-state" role="alert">
      <strong>نمایش این صفحه انجام نشد</strong>
      <p>خطایی در رابط مدیریت رخ داد. داده‌ای تغییر نکرده است.</p>
      <button className="button secondary-button" type="button" onClick={reset}>تلاش دوباره</button>
    </div>
  );
}
