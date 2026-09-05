export function PageHeader({ eyebrow, title, description, actions }: { eyebrow?: string; title: string; description: string; actions?: React.ReactNode }) {
  return (
    <header className="page-header">
      <div>
        {eyebrow && <p className="eyebrow">{eyebrow}</p>}
        <h1>{title}</h1>
        <p>{description}</p>
      </div>
      {actions && <div className="page-actions">{actions}</div>}
    </header>
  );
}

export function EmptyState({ title = "داده‌ای برای نمایش نیست", description = "سرویس در این بازه رکوردی برنگردانده است." }: { title?: string; description?: string }) {
  return <div className="state-box"><strong>{title}</strong><p>{description}</p></div>;
}

export function ErrorState({ message, code, requestId }: { message: string; code?: string; requestId?: string }) {
  return (
    <div className="state-box error-state" role="alert">
      <strong>دریافت داده انجام نشد</strong>
      <p>{message}</p>
      {(code || requestId) && <p className="support-code" dir="ltr">{[code, requestId].filter(Boolean).join(" · ")}</p>}
      <a className="text-link" href="">تلاش دوباره</a>
    </div>
  );
}
