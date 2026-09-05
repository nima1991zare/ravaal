import { NextResponse, type NextRequest } from "next/server";

import { ADMIN_API, parseAdminLoginResponse } from "@/lib/admin-contract";
import { isRecord } from "@/lib/api";
import { normalizeApiError } from "@/lib/api-errors";
import { SESSION_COOKIE } from "@/lib/session-constants";

function apiUrl(path: string): URL {
  if (!process.env.API_BASE_URL) throw new Error("API_BASE_URL is not configured");
  return new URL(path, process.env.API_BASE_URL);
}

export async function POST(request: NextRequest) {
  try {
    const origin = request.headers.get("origin");
    if (origin && origin !== request.nextUrl.origin) {
      return NextResponse.json({ message: "مبدأ درخواست معتبر نیست." }, { status: 403 });
    }
    if (request.headers.get("content-type")?.includes("application/json") !== true) {
      return NextResponse.json({ message: "نوع درخواست معتبر نیست." }, { status: 415 });
    }

    const body = await request.json();
    if (!isRecord(body) || typeof body.email !== "string" || typeof body.password !== "string" || typeof body.mfaCode !== "string") {
      return NextResponse.json({ message: "ایمیل، گذرواژه و کد ورود دومرحله‌ای را کامل وارد کنید." }, { status: 400 });
    }

    const response = await fetch(apiUrl(ADMIN_API.auth.login), {
      method: "POST",
      cache: "no-store",
      headers: { Accept: "application/json", "Content-Type": "application/json" },
      body: JSON.stringify({ email: body.email.trim(), password: body.password, mfaCode: body.mfaCode }),
    });
    const payload = await response.json().catch(() => null);

    if (!response.ok || !isRecord(payload)) {
      return NextResponse.json(normalizeApiError(payload, response.status), { status: response.status || 502 });
    }

    const login = parseAdminLoginResponse(payload);
    if (!login) {
      return NextResponse.json({ message: "پاسخ ورود سرویس معتبر نیست.", code: "INVALID_AUTH_RESPONSE" }, { status: 502 });
    }

    const result = NextResponse.json({ ok: true });
    result.cookies.set(SESSION_COOKIE, login.accessToken, {
      httpOnly: true,
      sameSite: "strict",
      secure: process.env.NODE_ENV === "production",
      path: "/",
      maxAge: login.expiresIn,
      priority: "high",
    });
    return result;
  } catch {
    return NextResponse.json({ message: "سرویس ورود در دسترس نیست.", code: "AUTH_UNAVAILABLE" }, { status: 503 });
  }
}
