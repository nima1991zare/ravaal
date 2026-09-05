import type { Metadata } from "next";
import Link from "next/link";

export const metadata: Metadata = { title: "دسترسی محدود" };

export default function ForbiddenPage() {
  return (
    <section className="state-box permission-state">
      <p className="eyebrow">دسترسی محدود</p>
      <h1>این بخش در نقش شما نیست</h1>
      <p>عملیات در رابط پنهان می‌شوند، اما مرجع نهایی مجوز همیشه سرویس پشتیبان است.</p>
      <Link className="button secondary-button" href="/">بازگشت به بخش مجاز</Link>
    </section>
  );
}
