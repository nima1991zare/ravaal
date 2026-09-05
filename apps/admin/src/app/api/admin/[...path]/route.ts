import { NextResponse, type NextRequest } from "next/server";

import { ADMIN_API_PREFIX, isAllowedAdminMutation, isIdempotencyKey } from "@/lib/admin-contract";
import { normalizeApiError } from "@/lib/api-errors";
import { SESSION_COOKIE } from "@/lib/session-constants";

async function forward(request: NextRequest, context: RouteContext<"/api/admin/[...path]">) {
  const origin = request.headers.get("origin");
  if (origin && origin !== request.nextUrl.origin) {
    return NextResponse.json({ message: "مبدأ درخواست معتبر نیست." }, { status: 403 });
  }

  const token = request.cookies.get(SESSION_COOKIE)?.value;
  if (!token) return NextResponse.json({ message: "نشست معتبر نیست." }, { status: 401 });
  const idempotencyKey = request.headers.get("idempotency-key");
  if (!isIdempotencyKey(idempotencyKey)) {
    return NextResponse.json({ message: "کلید یکتای درخواست معتبر نیست." }, { status: 400 });
  }

  const { path } = await context.params;
  const joinedPath = path.join("/");
  if (!isAllowedAdminMutation(request.method, joinedPath)) {
    return NextResponse.json({ message: "مسیر یا روش درخواست مجاز نیست." }, { status: 405 });
  }

  const contentType = request.headers.get("content-type") || "";
  if (!contentType.includes("application/json")) {
    return NextResponse.json({ message: "فقط درخواست JSON پذیرفته می‌شود." }, { status: 415 });
  }

  try {
    if (!process.env.API_BASE_URL) throw new Error("API_BASE_URL is not configured");
    const baseUrl = new URL(process.env.API_BASE_URL);
    const target = new URL(`${ADMIN_API_PREFIX}/${joinedPath}`, baseUrl);
    if (target.origin !== baseUrl.origin) throw new Error("Invalid target origin");

    const body = await request.text();
    if (body.length > 128_000) {
      return NextResponse.json({ message: "حجم درخواست بیش از حد مجاز است." }, { status: 413 });
    }
    let parsedBody: unknown;
    try {
      parsedBody = JSON.parse(body) as unknown;
    } catch {
      return NextResponse.json({ message: "بدنه JSON معتبر نیست." }, { status: 400 });
    }
    if (joinedPath.endsWith("/entitlements/adjust")) {
      const reason = typeof parsedBody === "object" && parsedBody !== null ? (parsedBody as Record<string, unknown>).reason : null;
      if (typeof reason !== "string" || !reason.trim()) {
        return NextResponse.json({ message: "ثبت دلیل برای اصلاح دسترسی الزامی است." }, { status: 400 });
      }
    }
    if (joinedPath === "campaigns" && (parsedBody as Record<string, unknown>)?.consentRequired !== true) {
      return NextResponse.json({ message: "کمپین بدون الزام رضایت قابل ثبت نیست." }, { status: 400 });
    }

    const upstream = await fetch(target, {
      method: request.method,
      cache: "no-store",
      headers: {
        Accept: "application/json",
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
        "Idempotency-Key": idempotencyKey,
      },
      body,
    });
    const payload = await upstream.json().catch(() => null);
    if (!upstream.ok) {
      return NextResponse.json(normalizeApiError(payload, upstream.status), { status: upstream.status });
    }
    return NextResponse.json(payload ?? { ok: true }, { status: upstream.status });
  } catch {
    return NextResponse.json({ message: "سرویس مدیریت در دسترس نیست.", code: "ADMIN_API_UNAVAILABLE" }, { status: 503 });
  }
}

export const POST = forward;
export const PATCH = forward;
