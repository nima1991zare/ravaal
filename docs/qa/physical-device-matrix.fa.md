# ماتریس تست دستگاه فیزیکی

| دستگاه | سناریو |
|---|---|
| تلفن کوچک (320dp) | Today/Inbox، وایرفریم، 48dp، تقویم ۷روزه در بزرگترین متن |
| میان‌رده اندروید ۱۱ | نصب، migration، cold start <1s، Doze، reboot، مصرف باتری |
| پرچمدار اندروید ۱۵ | اعلان دقیق، POST_NOTIFICATIONS، exact alarm fallback |
| تبلت 10" | navigation rail راست، master/detail، landscape |
| بدون GMS | نصب مایکت، خرید ۱۰۰ ریالی، همگام‌سازی، اعلان محلی |

## چک‌لیست اعلان
- [ ] reboot → reschedule
- [ ] update → reschedule
- [ ] TIME_SET / TIMEZONE_CHANGED
- [ ] Doze + battery saver
- [ ] تکمیل از notification action → cancel sibling

## چک‌لیست دسترس‌پذیری
- [ ] TalkBack ترتیب RTL
- [ ] بزرگترین متن بدون بریدگی
- [ ] reduced motion
- [ ] کنتراست 4.5:1 روشن و تاریک
