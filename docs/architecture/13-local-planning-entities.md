# موجودیت‌های برنامه‌ریزی محلی (schema v4)

این سند تصمیم‌های داده‌ای نسخه ۰.۲.۰ را ثبت می‌کند: دسته‌بندی، جلسه، زیرکار،
جلسه تمرکز و فیلدهای تازه کار و عادت.

## جدول‌های تازه

| جدول | کلید | توضیح |
|---|---|---|
| `projects` | `id` | دسته‌بندی با رنگ (`color_index`) و نشان (`icon_index`) |
| `subtasks` | `id` | زیرکار با `task_id` و `sort_order` |
| `meetings` | `id` | جلسه با `local_date`، `start_minutes`، `end_minutes`، وضعیت و شرکت‌کنندگان |
| `focus_sessions` | `id` | جلسه تمرکز با `planned_minutes` و `elapsed_seconds` |

## ستون‌های افزوده

- `tasks`: `project_id`، `notes`، `priority`، `duration_minutes`، `reminder_lead`، `repeat_rule`، `sort_order`
- `habits`: `schedule_mask`، `reminder_minutes`، `color_index`

مهاجرت `3 → 4` فقط `addColumn` و `createTable` است؛ هیچ داده‌ای بازنویسی یا حذف
نمی‌شود و ایندکس‌های `meetings_date_idx` و `subtasks_task_idx` با
`IF NOT EXISTS` ساخته می‌شوند.

## چرا این موجودیت‌ها همگام‌سازی نمی‌شوند

قرارداد همگام‌سازی سرور فقط `task`، `habit`، `habit_entry` و `setting` را
می‌شناسد. ارسال موجودیت تازه بدون تغییر سرور، batch را رد می‌کند و صف outbox را
مسدود می‌کند. بنابراین:

- ساخت و ویرایش دسته، جلسه، زیرکار و جلسه تمرکز هیچ عملیاتی در outbox ثبت نمی‌کند.
- `updateTaskDetails` فقط وقتی چیزی صف می‌کند که `title` یا `dueAt` عوض شده باشد؛
  `priority`، `notes`، `project_id`، `repeat_rule` و `reminder_lead` محلی می‌مانند.
- برای همگام‌سازی این موجودیت‌ها، سرور باید نوع تازه و شماره revision خودش را
  اضافه کند؛ تا آن زمان رفتار برنامه «local-first و بدون از دست رفتن داده» است.

## قواعد وابسته به داده

- حذف دسته، کار و جلسه‌اش را حذف نمی‌کند؛ فقط `project_id` را `NULL` می‌کند.
- تکمیل کار تکرارشونده، رخداد بعدی را با همان فیلدها می‌سازد و از سقف رایگان عبور
  می‌کند تا شمار کارهای فعال ثابت بماند.
- خالی‌کردن زباله‌دان، زیرکارهای همان کارها را هم پاک می‌کند.
- `reminder_lead` و `reminder_minutes` تنها منبع زمان‌بندی آلارم‌اند؛ در هر اجرا
  `restorePendingReminders` آلارم‌های آینده را دوباره می‌سازد، چون reboot و نصب
  دوباره آلارم‌ها را پاک می‌کند در حالی که رکوردها باقی می‌مانند.
