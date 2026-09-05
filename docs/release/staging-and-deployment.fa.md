# استقرار staging و production

## محیط‌ها
| محیط | دامنه API | دامنه Admin | DB/Redis/S3 | OTP | پرداخت |
|---|---|---|---|---|---|
| development | http://localhost:3000 | http://localhost:3001 | docker-compose local | کد مستقیم در پاسخ (فقط dev) | stub محلی |
| staging | https://api-staging.ravaal.ir | https://admin-staging.ravaal.ir | منابع ایزوله managed | ارائه‌دهنده staging | کالای ۱۰۰ ریالی مایکت |
| production | https://api.ravaal.ir | https://admin.ravaal.ir | HA ایزوله + بکاپ رمز شده | ارائه‌دهنده production | `ravaal_premium_30d` |

## راه‌اندازی local
```bash
docker compose -f infra/docker-compose.yml up -d
npm --prefix apps/api run migration:run
npm --prefix apps/api run seed:dev  # فقط dev: ادمین staging
flutter --dart-define=RAVAAL_API_BASE_URL=https://api-staging.ravaal.ir run
```

## استقرار staging
1. بیلد API/Admin از Dockerfile و push به registry
2. تنظیم secret manager (JWT, HMAC, 32-byte base64 keys, MYKET_SERVER_TOKEN, SMS_PROVIDER*)
3. اجرای migration و health check `/health`
4. تست OTP واقعی، خرید ۱۰۰ ریالی، verify سرور، همگام‌سازی دو دستگاه، تعارض متنی
5. تثبیت versionCode و rollout در مایکت با 10% کاربر

## مانیتورینگ
- لاگ ساختاریافته با traceId، بدون داده شخصی
- آلرت crash/ANR، خطای verify، و صف consume
- بکاپ رمز شده با تست بازیابی و RPO/RTO مصوب
