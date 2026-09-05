export type ApiErrorShape = {
  message: string;
  code?: string;
  requestId?: string;
};

type UnknownRecord = Record<string, unknown>;

function asRecord(value: unknown): UnknownRecord | null {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? (value as UnknownRecord)
    : null;
}

function safeText(value: unknown, maxLength: number): string | undefined {
  if (typeof value !== "string") return undefined;
  const normalized = value.replace(/[\r\n\t]+/g, " ").trim();
  return normalized ? normalized.slice(0, maxLength) : undefined;
}

export function normalizeApiError(payload: unknown, status: number): ApiErrorShape {
  const record = asRecord(payload);
  const nested = asRecord(record?.error);
  const rawMessage = record?.message ?? nested?.message;
  const message = Array.isArray(rawMessage)
    ? rawMessage.map((item) => safeText(item, 160)).filter(Boolean).join("، ")
    : safeText(rawMessage, 320);

  return {
    message: message || (status === 401 ? "نشست شما معتبر نیست. دوباره وارد شوید." : "دریافت پاسخ از سرویس انجام نشد."),
    code: safeText(record?.code ?? nested?.code, 80),
    requestId: safeText(record?.requestId ?? nested?.requestId, 120),
  };
}
