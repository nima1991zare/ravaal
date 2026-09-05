import "server-only";

import { cookies } from "next/headers";

import { ADMIN_API_PREFIX } from "./admin-contract";
import { normalizeApiError, type ApiErrorShape } from "./api-errors";
import { SESSION_COOKIE } from "./session-constants";

export type JsonRecord = Record<string, unknown>;

export type ApiResult<T> =
  | { ok: true; data: T }
  | { ok: false; status: number; error: ApiErrorShape };

function getApiBaseUrl(): URL {
  const configured = process.env.API_BASE_URL;
  if (!configured) throw new Error("API_BASE_URL is not configured");

  const url = new URL(configured);
  if (url.protocol !== "http:" && url.protocol !== "https:") {
    throw new Error("API_BASE_URL must use http or https");
  }
  return url;
}

export async function apiRequest<T>(path: string, init: RequestInit = {}): Promise<ApiResult<T>> {
  try {
    if (!path.startsWith(`${ADMIN_API_PREFIX}/`)) throw new Error("Non-canonical admin API path");
    const token = (await cookies()).get(SESSION_COOKIE)?.value;
    if (!token) return { ok: false, status: 401, error: normalizeApiError(null, 401) };

    const baseUrl = getApiBaseUrl();
    const url = new URL(path, baseUrl);
    if (url.origin !== baseUrl.origin) throw new Error("API path escaped configured origin");

    const response = await fetch(url, {
      ...init,
      cache: "no-store",
      headers: {
        Accept: "application/json",
        Authorization: `Bearer ${token}`,
        ...init.headers,
      },
    });
    const payload = await response.json().catch(() => null) as T | unknown;

    if (!response.ok) {
      return { ok: false, status: response.status, error: normalizeApiError(payload, response.status) };
    }
    return { ok: true, data: payload as T };
  } catch {
    return {
      ok: false,
      status: 503,
      error: { message: "ارتباط با سرویس مدیریت برقرار نشد.", code: "ADMIN_API_UNAVAILABLE" },
    };
  }
}

export function recordsFrom(payload: unknown): JsonRecord[] {
  if (Array.isArray(payload)) return payload.filter(isRecord);
  if (!isRecord(payload)) return [];
  for (const key of ["items", "data", "results", "records"]) {
    const value = payload[key];
    if (Array.isArray(value)) return value.filter(isRecord);
  }
  return [];
}

export function isRecord(value: unknown): value is JsonRecord {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
