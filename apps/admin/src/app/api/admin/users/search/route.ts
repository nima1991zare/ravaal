import { NextResponse, type NextRequest } from "next/server";

import { ADMIN_API } from "@/lib/admin-contract";
import { isRecord, recordsFrom } from "@/lib/api";
import { normalizeApiError } from "@/lib/api-errors";
import { SESSION_COOKIE } from "@/lib/session-constants";

const SAFE_FIELDS = ["id", "identifierMasked", "phoneMasked", "status", "premiumStatus", "lastActiveAt"] as const;

export async function POST(request: NextRequest) {
  const origin = request.headers.get("origin");
  if (origin && origin !== request.nextUrl.origin) return NextResponse.json({ message: "مبدأ درخواست معتبر نیست." }, { status: 403 });
  const token = request.cookies.get(SESSION_COOKIE)?.value;
  if (!token) return NextResponse.json({ message: "نشست معتبر نیست." }, { status: 401 });

  const body = await request.json().catch(() => null);
  if (!isRecord(body) || typeof body.query !== "string" || body.query.trim().length < 3 || body.query.length > 128) {
    return NextResponse.json({ message: "شناسه جست‌وجو باید دست‌کم ۳ نویسه باشد." }, { status: 400 });
  }

  try {
    if (!process.env.API_BASE_URL) throw new Error("API_BASE_URL is not configured");
    const upstream = await fetch(new URL(ADMIN_API.userSearch, process.env.API_BASE_URL), {
      method: "POST",
      cache: "no-store",
      headers: { Accept: "application/json", Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ query: body.query.trim() }),
    });
    const payload = await upstream.json().catch(() => null);
    if (!upstream.ok) return NextResponse.json(normalizeApiError(payload, upstream.status), { status: upstream.status });

    const safeRecords = recordsFrom(payload).map((record) => Object.fromEntries(SAFE_FIELDS.filter((field) => record[field] !== undefined).map((field) => [field, record[field]])));
    return NextResponse.json({ items: safeRecords });
  } catch {
    return NextResponse.json({ message: "سرویس جست‌وجو در دسترس نیست.", code: "ADMIN_API_UNAVAILABLE" }, { status: 503 });
  }
}
