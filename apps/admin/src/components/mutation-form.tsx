"use client";

import { useRouter } from "next/navigation";
import { useRef, useState, type FormEvent } from "react";

type Field = {
  name: string;
  label: string;
  type?: "text" | "number" | "datetime-local" | "textarea" | "select" | "checkbox" | "json";
  required?: boolean;
  hint?: string;
  options?: readonly { value: string; label: string }[];
  min?: number;
  max?: number;
  minLength?: number;
  maxLength?: number;
  pattern?: string;
};

export type MutationFormConfig = {
  title: string;
  description: string;
  endpoint: string;
  method?: "POST" | "PUT" | "PATCH" | "DELETE";
  submitLabel: string;
  confirmTitle: string;
  confirmDescription: string;
  fields: readonly Field[];
  consentRequired?: boolean;
};

function payloadFrom(form: FormData, fields: readonly Field[]): Record<string, unknown> {
  const payload: Record<string, unknown> = {};
  for (const field of fields) {
    if (field.type === "checkbox") {
      payload[field.name] = form.get(field.name) === "on";
      continue;
    }
    const raw = form.get(field.name);
    if (typeof raw !== "string" || raw === "") continue;
    if (field.type === "number") payload[field.name] = Number(raw);
    else if (field.type === "json") payload[field.name] = JSON.parse(raw);
    else payload[field.name] = raw;
  }
  return payload;
}

export function MutationForm({ config }: { config: MutationFormConfig }) {
  const router = useRouter();
  const dialog = useRef<HTMLDialogElement>(null);
  const form = useRef<HTMLFormElement>(null);
  const [pending, setPending] = useState(false);
  const [error, setError] = useState("");
  const [success, setSuccess] = useState("");
  const [prepared, setPrepared] = useState<Record<string, unknown> | null>(null);
  const [idempotencyKey, setIdempotencyKey] = useState("");

  function prepare(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError("");
    setSuccess("");
    try {
      const payload = payloadFrom(new FormData(event.currentTarget), config.fields);
      if (config.consentRequired) payload.consentRequired = true;
      setPrepared(payload);
      setIdempotencyKey(crypto.randomUUID());
      dialog.current?.showModal();
    } catch {
      setError("ساختار JSON معتبر نیست. مقدار را بررسی کنید.");
    }
  }

  async function confirm() {
    if (!prepared) return;
    setPending(true);
    setError("");

    const identifier = typeof prepared.id === "string" ? encodeURIComponent(prepared.id) : "";
    const endpoint = config.endpoint.replace("{id}", identifier);
    try {
      const response = await fetch(endpoint, {
        method: config.method || "POST",
        headers: { "Content-Type": "application/json", "Idempotency-Key": idempotencyKey },
        body: JSON.stringify(prepared),
      });
      const payload = await response.json().catch(() => null);
      if (!response.ok) {
        setError(typeof payload?.message === "string" ? payload.message : "ثبت تغییر انجام نشد.");
        return;
      }
      dialog.current?.close();
      form.current?.reset();
      setPrepared(null);
      setIdempotencyKey("");
      setSuccess("تغییر ثبت شد. نتیجه نهایی پس از تأیید سرویس اعمال می‌شود.");
      router.refresh();
    } catch {
      setError("ارتباط با سرویس برقرار نشد. دوباره تلاش کنید.");
    } finally {
      setPending(false);
    }
  }

  return (
    <details className="action-panel">
      <summary>{config.title}</summary>
      <div className="action-content">
        <p className="muted">{config.description}</p>
        {error && <p className="error-message" role="alert">{error}</p>}
        {success && <p className="success-message" role="status">{success}</p>}
        <form ref={form} className="form-grid" onSubmit={prepare}>
          {config.fields.map((field) => (
            <div className={field.type === "checkbox" ? "field checkbox-field" : "field"} key={field.name}>
              {field.type === "checkbox" ? (
                <label><input name={field.name} type="checkbox" /> <span>{field.label}</span></label>
              ) : (
                <>
                  <label htmlFor={`${config.title}-${field.name}`}>{field.label}{field.required && <span aria-hidden="true"> *</span>}</label>
                  {field.type === "textarea" || field.type === "json" ? (
                    <textarea id={`${config.title}-${field.name}`} name={field.name} required={field.required} minLength={field.minLength} maxLength={field.maxLength} rows={field.type === "json" ? 5 : 3} dir={field.type === "json" ? "ltr" : undefined} />
                  ) : field.type === "select" ? (
                    <select id={`${config.title}-${field.name}`} name={field.name} required={field.required} defaultValue="">
                      <option value="" disabled>انتخاب کنید</option>
                      {field.options?.map((option) => <option key={option.value} value={option.value}>{option.label}</option>)}
                    </select>
                  ) : (
                    <input id={`${config.title}-${field.name}`} name={field.name} type={field.type || "text"} required={field.required} min={field.min} max={field.max} minLength={field.minLength} maxLength={field.maxLength} pattern={field.pattern} dir={field.name === "id" || field.name.toLowerCase().includes("version") ? "ltr" : undefined} />
                  )}
                  {field.hint && <small>{field.hint}</small>}
                </>
              )}
            </div>
          ))}
          {config.consentRequired && <p className="consent-note">این کمپین فقط برای کاربران دارای رضایت معتبر ارسال می‌شود. سرویس پیش از ارسال دوباره رضایت را کنترل می‌کند.</p>}
          <button className="button primary-button" type="submit">{config.submitLabel}</button>
        </form>
      </div>
      <dialog ref={dialog} className="confirm-dialog" aria-labelledby="confirm-title">
        <h2 id="confirm-title">{config.confirmTitle}</h2>
        <p>{config.confirmDescription}</p>
        {error && <p className="error-message" role="alert">{error}</p>}
        <div className="dialog-actions">
          <button className="button secondary-button" type="button" onClick={() => dialog.current?.close()} autoFocus>بازگشت</button>
          <button className="button danger-button" type="button" onClick={confirm} disabled={pending}>{pending ? "در حال ثبت…" : "تأیید و ثبت"}</button>
        </div>
      </dialog>
    </details>
  );
}
