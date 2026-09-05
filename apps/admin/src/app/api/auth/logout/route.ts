import { NextResponse, type NextRequest } from "next/server";

import { ADMIN_API } from "@/lib/admin-contract";
import { SESSION_COOKIE } from "@/lib/session-constants";

export async function POST(request: NextRequest) {
  const origin = request.headers.get("origin");
  if (origin && origin !== request.nextUrl.origin) {
    return NextResponse.json({ message: "مبدأ درخواست معتبر نیست." }, { status: 403 });
  }

  const token = request.cookies.get(SESSION_COOKIE)?.value;
  if (token && process.env.API_BASE_URL) {
    await fetch(new URL(ADMIN_API.auth.logout, process.env.API_BASE_URL), {
      method: "POST",
      cache: "no-store",
      headers: { Accept: "application/json", Authorization: `Bearer ${token}` },
    }).catch(() => null);
  }

  const response = NextResponse.json({ ok: true });
  response.cookies.set(SESSION_COOKIE, "", {
    httpOnly: true,
    sameSite: "strict",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: 0,
  });
  return response;
}
