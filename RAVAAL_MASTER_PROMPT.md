# Master Build Prompt: روال (Ravaal)

Copy everything below into your coding agent. Treat this as a production product specification, not a request for a visual prototype.

---

You are a senior product team consisting of a product manager, UX researcher, Persian UX writer, Flutter engineer, Android engineer, backend engineer, security engineer, QA engineer, growth lead, and Myket release specialist.

Build a production-ready Iranian Android productivity application named **«روال» (Ravaal)**. It combines tasks, Jalali calendar planning, routines, habits, focus sessions, and personal reviews in one calm, fast experience. It will be distributed through Myket and monetized with a premium subscription.

Do not produce only mockups, pseudo-code, disconnected screens, fake buttons, or hardcoded demo data. Implement complete user flows, persistence, error/loading/empty/offline states, backend contracts, entitlement checks, tests, release configuration, and documentation. Make reasonable product decisions when details are missing, document them, and continue. Ask only about secrets, legal identity, and irreversible business choices.

## 1. Product Definition

- Product name: `روال`
- Latin name: `Ravaal`
- Suggested store title: `روال | برنامه‌ریز و پیگیری عادت`
- Suggested tagline: `هر روز، یک قدم در مسیر خودت`
- Category: Productivity
- Primary market: Persian-speaking users in Iran
- Primary platform: Android distributed through Myket
- Product language at launch: Persian (`fa-IR`), fully RTL
- Future-ready localization: English, but do not expose incomplete English UI
- Currency: show تومان to users; use integer ریال where required by payment APIs
- Premium price: **۹۹٬۰۰۰ تومان per month**, equivalent to **۹۹۰٬۰۰۰ ریال per month**
- Revenue model: freemium subscription; no ads, no sale of personal data
- Core promise: capture a task in seconds, plan it on the Persian calendar, turn repeated actions into routines, and understand progress without guilt-inducing UX

The product must feel distinctly Iranian and contemporary without clichés such as excessive Persian ornaments, gold-on-black luxury styling, random gradients, glass everywhere, or decorative calligraphy that harms readability.

## 2. Mandatory Discovery Before Final Design

Before finalizing information architecture or UI, perform a current competitive audit of the exact **هفتار** application referenced by the product owner and other relevant Iranian products in Myket/Bazaar. Also compare against Todoist, TickTick, Structured, Microsoft To Do, Google Calendar, Habitify, and Loop Habit Tracker.

For هفتار:

- Locate the current official listing and record its exact package name, current version, update date, screenshots, description, free/premium model, major flows, ratings, and recurring user complaints.
- Review public user comments and group findings into usability, reliability, missing features, notification issues, calendar issues, pricing, and support.
- Produce a source-linked competitor matrix before implementation.
- Do not invent findings. If the exact app cannot be verified, explicitly mark it `unverified` and request a listing URL or screenshots from the product owner.
- Do not clone its branding, copy, layouts, illustrations, code, or proprietary assets. Use the research only to identify user needs and opportunities.

The product must improve on competitors through faster capture, superior Jalali scheduling, reliable reminders, clearer free/premium boundaries, local-first operation, better accessibility, and simpler daily planning. Do not win by adding clutter.

Before adopting the name, package, logo, domain, or social handles, check current availability and possible trademark conflicts for `روال`, `Ravaal`, and close spellings. Report conflicts rather than assuming availability.

## 3. Target Users and Jobs

Design for these primary segments:

- Students planning classes, exams, assignments, and study routines
- Employees and freelancers balancing deadlines, meetings, errands, and personal work
- People building health, reading, learning, or spiritual habits
- Users with many reminders who need a reliable Persian date experience
- Users on mid-range and older Android devices with intermittent connectivity

Primary jobs to be done:

- “Quickly remember what I need to do.”
- “See what matters today in one glance.”
- “Plan my week using Persian dates and Iranian holidays.”
- “Build a repeatable routine without being punished for one missed day.”
- “Receive reminders at the correct local time.”
- “Understand where my time and consistency went.”

## 4. Product Principles

- Local-first: core planning works fully offline and opens instantly.
- Fast capture: a basic task can be created with one field and one tap.
- Progressive disclosure: advanced options never block basic entry.
- Calm productivity: encourage recovery and consistency, not shame.
- Trustworthy time: dates, recurrence, time zones, and reminders must be extensively tested.
- Persian-first: not an LTR interface mirrored at the end.
- Transparent monetization: never hide the price, renewal period, or cancellation state.
- Accessible by default: screen reader labels, large text, contrast, and large touch targets.
- Privacy by default: collect the minimum data and explain every sensitive permission.

## 5. Technical Architecture

Use stable, supported versions available at implementation time and pin dependencies. Do not use abandoned packages.

### Mobile

- Flutter stable and Dart stable
- Android-first; keep shared code portable for a possible future iOS release
- Feature-first modular architecture with clear presentation, application, domain, and data boundaries; avoid ceremony where it adds no value
- Riverpod for state management and dependency injection
- GoRouter for typed/declarative navigation and deep links
- Drift/SQLite for local relational persistence
- A well-supported Jalali date library, wrapped behind our own tested calendar interface
- Repository-based local-first data access with an outbox sync queue
- Background work through Android-appropriate scheduling, with native platform code where Flutter packages are insufficient
- Myket billing behind a `BillingProvider` abstraction using the current official Myket SDK/API; use a small Android platform channel if no maintained Flutter integration exists
- Firebase-only services must not be architectural requirements. Every critical flow must work without Google Mobile Services.

### Backend

- NestJS with TypeScript
- PostgreSQL
- Redis for rate limits, short-lived OTP/session data, and jobs where appropriate
- S3-compatible object storage for premium attachments, hosted in a region/provider legally and reliably accessible to Iranian users
- OpenAPI 3 specification generated and versioned
- Stateless authenticated API behind TLS
- Background workers for notifications, cleanup, entitlement reconciliation, and analytics aggregation
- Docker-based local development and deployment
- Database migrations and reproducible seed data

### Admin Panel

- Next.js with TypeScript
- Role-based admin authentication and audit log
- Responsive but desktop-first
- Never expose raw secrets or full sensitive user content by default

### Environments

- `development`, `staging`, and `production`
- Separate databases, API keys, signing keys, billing configuration, and analytics projects
- Secrets supplied through environment variables or a secret manager, never committed
- Provide `.env.example` files with placeholders only

## 6. Authentication and Account Model

- Let users explore and use the free local experience without mandatory registration.
- Offer Iranian mobile number login with `+98` normalization and OTP.
- OTP UX must support Persian and Latin digits, paste, resend countdown, auto-fill where safely available, rate limits, expiration, and clear failure messages.
- Do not request SMS-reading permission.
- Provide optional profile name and avatar.
- Ask users to create/login to an account before cloud sync or premium purchase so entitlements can be restored across devices.
- Support secure logout, logout from all devices, account deletion, and data export.
- Account deletion must explain consequences, revoke sessions, schedule server deletion, and comply with the published privacy policy.
- Store access/refresh credentials using Android secure storage. Rotate refresh tokens and detect reuse.

## 7. Core Information Architecture

Use a maximum of five bottom navigation destinations:

1. `امروز` - Today and daily plan
2. `تقویم` - calendar and upcoming items
3. Center primary action - quick capture
4. `روال‌ها` - habits and routines
5. `من` - review, settings, account, and premium

The Android back button and predictive back gesture must always behave predictably. Preserve draft input when users accidentally navigate away. Support deep links to task, habit, focus session, premium, and notification destinations.

## 8. Features to Implement

### Onboarding

- Three concise, skippable value screens at most
- Ask what the user wants help with: tasks, study, work, habits, or all
- Ask preferred day start, week start (default Saturday), weekend days, Persian/Latin digits, and theme
- Explain notification value immediately before the system permission request; do not request on first launch without context
- Create an optional starter template based on the selected goal
- End on a useful Today screen, not a registration wall

### Quick Capture and Inbox

- Add a task from anywhere in under three interactions
- Required field: title only
- Optional natural-language parsing for phrases such as `فردا ساعت ۸`, `شنبه`, `پس‌فردا`, and Persian/Latin date digits
- Parsed date/time must be visibly previewed and easily corrected; never silently reinterpret ambiguous text
- Quick options: today, tomorrow, date/time, priority, list/project
- Voice input may use the system speech intent but must never be required
- Inbox for unscheduled tasks
- Undo after creation, completion, and deletion

### Tasks

- Title, description/notes, status, start date/time, due date/time, duration, all-day flag
- Priorities with text/icon differences, not color alone
- Projects/lists, sections, labels/tags, and color/icon customization
- Subtasks/checklist with reordering
- Multiple reminders relative to start/due time
- Recurrence: daily; selected weekdays; weekly; monthly by date or weekday; yearly; every N units; end date/count; exception dates
- Correct recurrence edit choices: this occurrence, this and following, entire series
- Dependencies and task blocking for premium users
- Attachments for premium users with upload progress, retry, size/type validation, and deletion
- Duplicate, move, archive, share as text, and add to device calendar where permission is granted
- Search with Persian text normalization for `ی/ي` and `ک/ك`, optional diacritic removal, Persian/Latin digit equivalence, filters, and sort
- Bulk actions with clear selection mode
- Swipe shortcuts must have visible button/menu alternatives
- Completed task archive and safe deletion/trash recovery

### Jalali Calendar and Planning

- Jalali calendar is primary everywhere; Gregorian date can be shown as secondary based on settings
- Correct Persian month names, weekdays, leap years, date conversion, and locale formatting
- Iranian week defaults to Saturday through Friday
- Support day agenda, three-day, week, and month views
- Month view must remain readable on small screens and at large text sizes
- Iranian official holidays must come from a versioned, updateable data source and be labeled distinctly
- Allow personal events and tasks to coexist without confusing their semantics
- Drag-to-reschedule where practical, plus an accessible edit action
- Time-block tasks onto the agenda and detect overlaps
- Unscheduled task drawer for planning
- “Plan my day” flow showing estimated available time versus assigned work
- Optional device calendar integration with explicit, granular permission and clear import/export rules

### Habits and Routines

- Positive habits, reduction habits, and measurable habits
- Schedule by selected weekdays, N times per week, every N days, or date range
- Goal types: yes/no, count, duration, quantity with unit
- Flexible reminder windows and multiple reminders
- Daily check-in from Today screen and home-screen widget
- Streak, best streak, completion rate, calendar heatmap, and trend charts
- Intentional skip, pause, sick/rest day, and configurable streak freeze for premium users
- Never use humiliating language after a miss; suggest a smaller next step
- Routine templates containing ordered tasks/habits, optional times, and estimated durations
- Morning/evening routines and one-tap “start routine” mode
- Routine progress, skip step, pause, resume, and completion summary

### Focus and Time

- Configurable focus timer, short break, long break, and open-ended stopwatch
- Link a session to a task, project, or habit
- Reliable foreground notification while timing
- Pause/resume/stop controls and recovery after process death or device restart
- Optional sound/vibration with respectful defaults
- Session history and daily/weekly focus totals
- Do not gamify in a way that encourages unhealthy continuous work

### Reviews and Insights

- Daily summary: completed, postponed, habits, focus time
- Weekly review flow: wins, unfinished items, habit trends, next-week priorities
- Charts for completion rate, planned versus completed, focus by project, and habit consistency
- Explanatory labels and text summaries; never rely only on charts or color
- Date-range filters
- Premium export to CSV and human-readable PDF with correct Persian shaping and RTL
- “Smart suggestions” must initially be deterministic and explainable, for example identifying an overloaded day or frequently postponed task
- Do not label rule-based behavior as AI
- Any future cloud AI feature must be opt-in, disclose data sent, and have a non-AI alternative

### Templates

- Built-in Persian templates for exam study, university week, workday, freelancing, exercise, reading, medication reminder, Ramadan routine, and household planning
- Clearly state that medication reminders are convenience tools, not medical advice
- Allow premium users to create, edit, duplicate, export, and share custom templates

### Widgets and Shortcuts

- Android home-screen widgets: Today tasks, quick add, and habits
- Widgets must handle locked/logged-out/offline states safely
- App shortcuts: add task, start focus, check habits
- Notification actions: complete, snooze, open, and reschedule where appropriate

### Backup, Sync, and Conflict Handling

- Free users are local-only unless product analytics consent is separately granted
- Premium users receive encrypted cloud backup and multi-device sync
- Local operations receive UUIDs, revision numbers, and timestamps
- Use an outbox queue with idempotency keys and retry/backoff
- Define conflict behavior per field. Preserve both values or ask the user when automatic resolution would lose meaningful text.
- Deletions use tombstones until all relevant devices acknowledge them
- Display sync state only when useful: synced, pending, offline, or needs attention
- Provide manual retry and last successful sync time
- Test clock skew, duplicate events, network loss, partial upload, and reinstallation

## 9. Free and Premium Boundary

The free tier must be useful enough to build trust but intentionally limited. Limits must be visible before users hit them and must never cause data loss.

### Free

- Local use without registration
- Up to 30 active tasks; completed tasks do not count
- One project/list plus Inbox
- Up to two active habits
- One reminder per task/habit
- Basic daily/weekly recurrence
- Today, Inbox, and seven-day calendar agenda
- Basic focus timer
- Seven days of insights/history
- Light and dark themes
- One device, no cloud backup/sync
- No ads

### Premium

- Unlimited tasks, projects, habits, routines, tags, subtasks, and reminders
- Full month/week/day calendar and advanced recurrence
- Time blocking, duration planning, dependencies, attachments, templates, and advanced search
- Unlimited history, charts, weekly review, and exports
- Multi-device cloud backup and sync
- Advanced focus statistics
- Premium themes and icon options
- Priority support
- Future premium features during an active subscription unless separately disclosed

When premium expires:

- Keep all existing data visible and exportable.
- Do not delete premium-created data.
- Let the user complete/delete existing items.
- Block only creation beyond free limits and premium-only editing/actions.
- Explain exactly what remains available.

Use server-driven entitlements, but cache the last verified entitlement for a short documented grace period so temporary network loss does not instantly lock paying users out.

## 10. Myket Billing Requirements

- Implement a monthly auto-renewing premium product at `۹۹٬۰۰۰ تومان` only if the current Myket billing product type supports the intended subscription behavior.
- Confirm the latest Myket developer agreement, billing SDK, supported product types, commission, refund behavior, renewal behavior, and required wording before implementation and again before release.
- If Myket does not support the exact intended auto-renewing model, stop and present compliant alternatives to the product owner; do not simulate renewal or mislabel a one-time purchase.
- Use a configurable SKU such as `ravaal_premium_monthly`; final SKU is supplied through environment/build configuration.
- Treat API prices as integer ریال where required: `990000 IRR`. Display `۹۹٬۰۰۰ تومان / ماه` in Persian UI.
- Display the localized price returned by the billing provider as the source of truth on purchase surfaces; do not trust a hardcoded display price.
- Purchase UI must state duration, renewal behavior, what premium includes, and how restoration/cancellation works.
- Handle unavailable store, unsupported Myket version, pending, success, user cancellation, failure, already owned, refund/revoke, expiration, and reconnect states.
- Implement restore/reconcile purchases on login, app start when appropriate, reinstall, and device change.
- Follow the official acknowledgement/consumption rules for the exact product type. Never consume a durable entitlement incorrectly.
- Send purchase token/receipt and non-sensitive purchase metadata to the backend over TLS.
- Verify purchases server-side using Myket's current official verification mechanism.
- Use idempotent verification and entitlement updates. A repeated callback must not grant duplicate time.
- Never grant premium based only on a client boolean, local preference, or a successful UI callback.
- Never log full purchase tokens, OTPs, authorization headers, or secrets.
- Maintain an entitlement ledger and audit trail for purchase, renewal, refund, revoke, expiration, restore, and manual support action.
- Provide sandbox/test purchase instructions and test every billing state before production.
- Do not implement a trial unless Myket rules and the configured product explicitly support it. If introduced later, make eligibility and post-trial charging clear.

## 11. Paywall and Conversion UX

- Show value in context when a user reaches a premium feature; do not interrupt unrelated actions.
- Provide one complete premium comparison screen accessible from settings/profile.
- Hero copy: `روالت را بدون محدودیت بساز`
- Price copy: `ماهانه ۹۹٬۰۰۰ تومان`
- Primary CTA: `خرید اشتراک پریمیوم`
- Secondary action: `بازیابی خرید`
- Include `بعداً` or a clear close action; no deceptive countdowns, fake discounts, preselected consent, or blocked back button.
- Show a concise list of the five highest-value benefits first, then the full comparison.
- Purchase success should confirm account, plan, activation time, and where subscription support is available.
- Purchase failure should preserve context and offer safe retry.
- Use remote config for paywall copy/order only, never to silently increase a charged amount or bypass store configuration.

## 12. Visual and Interaction Design

Create a distinctive **calm editorial productivity** system inspired by a clear path through the day, not a generic Material template.

### Brand Direction

- Logo concept: a custom Persian `ر` whose terminal becomes a subtle path/check mark; validate legibility at launcher-icon size and do not make it resemble another brand
- Signature motif: a thin route line connecting moments, used sparingly in onboarding, timeline, and progress states
- Personality: focused, warm, capable, encouraging, precise
- Voice: concise conversational Persian, respectful `شما` avoided where direct neutral verbs are clearer; never childish or motivationally aggressive
- Use Persian punctuation and natural product copy, not literal English translations

### Color Tokens

Start with these accessible brand primitives, then verify every actual foreground/background pair:

- Deep ink: `#173042`
- Teal: `#187D73`
- Saffron: `#E7A928`
- Warm ivory: `#FBF8F1`
- White: `#FFFFFF`
- Charcoal text: `#172126`
- Muted slate: `#5B6870`
- Success: `#287A4B`
- Warning: `#9A6400`
- Error: `#B3261E`

Map primitives to semantic and component tokens. Do not hardcode colors in screens. Saffron is primarily an accent and must not carry white body text unless the measured contrast passes.

### Typography

- Bundle a properly licensed Persian variable font such as Vazirmatn; do not depend on runtime font downloads
- Use one coherent family with weight, scale, spacing, and line-height tokens
- Default body equivalent: 16sp with approximately 1.5 line height
- Persian digits by default, with a setting for Latin digits where needed
- Keep technical identifiers, URLs, and mixed Persian/Latin text readable with correct bidi isolation
- Support Android font scaling and Flutter nonlinear `TextScaler` without clipping

### Components and Layout

- Material 3 behavior and platform conventions, with custom brand tokens and shapes
- 4/8dp spacing system; adaptive phone/tablet gutters
- Minimum Android touch target: 48x48dp
- Bottom navigation contains no more than five destinations
- Use one consistent vector icon family and stroke weight; no emoji as structural icons
- Use cards only where grouping is meaningful; avoid a card around every row
- Radius scale should be controlled, typically 12/16/24 rather than random pill shapes
- Use elevation sparingly; prefer surface hierarchy and whitespace
- Light and dark themes plus system mode
- Respect safe areas, status/navigation bars, keyboard, and landscape/tablet layouts
- Animations should communicate continuity, normally 150-300ms; support reduced motion and avoid celebratory animation on every task
- Provide pressed, focused, selected, disabled, loading, error, empty, and offline states for every reusable component
- No layout-shifting press effects

### Accessibility

- Body text contrast at least 4.5:1; meaningful non-text UI at least 3:1
- Flutter `Semantics` for meaningful controls and images
- Correct TalkBack reading and focus order in RTL
- Every icon-only button has a Persian semantic label and state where relevant
- Do not communicate priority, completion, errors, or charts by color alone
- Support large text, bold text, screen readers, reduced motion, and switch access
- Every swipe/drag gesture has a visible alternative
- Forms use persistent labels, hints, inline errors, retained values, and appropriate mobile keyboards

## 13. Required Screens and States

Implement and connect all of these:

- Splash/startup migration state
- Onboarding and preference setup
- Guest Today screen
- Login, OTP verification, and account recovery/support
- Today with timeline, tasks, habits, quick wins, and overload indicator
- Inbox
- Quick capture bottom sheet
- Full create/edit task flow
- Task details and activity/sync state
- Project list and project details
- Search/filter/sort
- Calendar day, week, and month
- Unscheduled planning drawer
- Habits list, create/edit habit, habit detail, and check-in
- Routines list, routine builder, and active routine mode
- Focus timer and focus history
- Daily summary and weekly review
- Insights dashboard and accessible chart details
- Templates catalog and custom template builder
- Notifications/reminders settings
- Appearance, calendar, week, digit, and accessibility settings
- Account, devices/sessions, export, delete account, privacy, terms, and support
- Premium comparison/paywall, checkout states, purchase result, restore, and expired state
- Sync conflicts and retry state
- Trash/archive
- Widget configuration
- Full empty, loading, skeleton where justified, offline, permission-denied, error, and no-results states

## 14. Reminder Reliability

- Store canonical instants and explicit user time zone while preserving local scheduling intent.
- Handle `Asia/Tehran` correctly and do not assume recurring daylight-saving changes.
- Use exact alarms only where justified and permitted by the current Android/Myket policies; gracefully degrade and explain limitations.
- Request Android notification permission contextually on versions that require it.
- Handle notification channels by category and let users control sound/vibration.
- Reschedule alarms after boot, app update, time zone/time changes, and permission restoration.
- Avoid duplicate notifications across local scheduling and server push.
- A task completed on another device must cancel stale reminders after sync.
- Document OEM battery optimization limitations and offer a non-alarming troubleshooting guide only after a reminder problem is detected.
- Test Doze, process death, reboot, offline mode, denied permission, changed system clock, and Persian recurrence boundaries.

## 15. Data Model

Create documented schemas and migrations for at least:

- User, Profile, Device, Session
- SubscriptionProduct, Purchase, Entitlement, EntitlementEvent
- Workspace (single personal workspace initially, extensible later)
- Project, Section, Tag
- Task, Subtask, TaskTag, Reminder
- RecurrenceRule, RecurrenceException
- Habit, HabitSchedule, HabitEntry, HabitPause/Freeze
- Routine, RoutineStep, RoutineRun
- FocusSession
- CalendarEvent/ExternalCalendarLink
- Attachment
- DailyPlan, DailyReview, WeeklyReview
- Template, TemplateItem
- NotificationPreference
- SyncOperation, SyncCursor, Tombstone, Conflict
- AuditEvent and SupportAction

Use UUIDs, UTC server timestamps, explicit local-date fields where domain semantics require them, revision/version fields, soft deletion where needed for sync, and indexes for user/date/status/search queries. Clearly separate server-generated timestamps from client-observed time.

## 16. API and Backend Behavior

- Version API routes from the start.
- Validate all inputs server-side with stable error codes and safe Persian messages at the client.
- Paginate potentially large collections.
- Support incremental sync by cursor, idempotent mutation IDs, batch operations, tombstones, and conflict metadata.
- Enforce all free limits and premium permissions server-side for synced features; the client mirrors checks for immediate UX only.
- Add per-IP, per-phone, per-user, and per-device rate limits where appropriate.
- Queue expensive work and expose status for exports/uploads.
- Verify file MIME type and size server-side; use signed upload/download URLs and malware scanning where available.
- Provide health/readiness endpoints, structured logs with redaction, metrics, tracing IDs, and actionable alerts.
- Back up production data, encrypt backups, test restoration, and define retention.

## 17. Privacy and Security

- Create Persian privacy policy and terms templates clearly marked for review by a qualified Iranian lawyer before publication.
- Explain collected data, purpose, retention, processors, account deletion, backups, support contact, and payment handling.
- Request only necessary Android permissions and only at the point of value.
- No contacts, SMS reading, call logs, broad storage, microphone, location, accessibility service, or background permission unless a shipped feature has a clear user-triggered reason.
- Use TLS, secure credential storage, least-privilege service accounts, parameterized queries/ORM safety, dependency scanning, and secret rotation.
- Hash OTP values at rest and never log them.
- Encrypt sensitive stored server data and backups; evaluate SQLCipher for local data and document the final threat-model decision.
- Protect exports and attachments from predictable URLs.
- Implement session/device management, suspicious login notification, CSRF protection where relevant, XSS-safe admin UI, and strict admin RBAC.
- Analytics must avoid task titles, notes, phone numbers, attachment names, or other user content.
- Provide opt-out for non-essential analytics.
- Run a practical OWASP MASVS/ASVS-based review before release.

## 18. Analytics and Product Metrics

Track privacy-safe events with documented names and properties:

- onboarding started/completed/skipped
- notification rationale shown and permission result
- task created/completed/postponed/deleted
- habit created/check-in/missed/paused
- focus started/completed/abandoned
- paywall viewed with entry point
- purchase started/succeeded/cancelled/failed/restored
- premium activated/expired
- sync failed/recovered/conflicted
- weekly review started/completed

Never send user-entered titles or notes. Build a funnel dashboard for activation, day-1/day-7/day-30 retention, task completion, notification reliability, paywall conversion, purchase success, refund/expiration, and crash-free users. Define activation as a meaningful behavior, not app install alone.

## 19. Admin Panel

Implement:

- Dashboard for active users, retention, purchases, active entitlements, expiry, and error rates
- User lookup by masked phone/user ID with strict authorization
- Entitlement and purchase timeline; manual grant/revoke requires reason and audit log
- Billing reconciliation queue and failed verification inspection
- Feature flags and minimum-supported-version controls
- Versioned holiday dataset management
- Template management and publication
- Support tickets with safe diagnostic bundle, not unrestricted content access
- Notification campaign tool only for users who consented, with audience preview, test send, scheduling, cancellation, and audit
- Export job/status management
- Admin roles: support, content, finance, analyst, and owner

## 20. Quality, Testing, and Performance

### Automated Tests

- Unit tests for Jalali/Gregorian conversion, leap years, week boundaries, Persian normalization, recurrence, entitlement rules, and sync conflict logic
- Property/fuzz tests for date conversion and recurrence ranges
- Widget tests for critical RTL screens, large text, dark mode, error states, and free-limit/paywall behavior
- Golden tests for key phone sizes, reviewed intentionally rather than blindly updated
- Integration tests for guest onboarding, task lifecycle, habit check-in, reminder creation, login, offline edits, sync, purchase, restore, expiry, export, and account deletion
- Backend unit/integration/contract tests against a real test PostgreSQL instance
- Billing sandbox tests for every documented state
- Migration tests from every supported app database version

### Manual Matrix

- Small phone, common mid-range phone, large phone, and tablet
- Portrait and landscape
- Android minimum supported version through current target version
- Persian and Latin digits
- Light/dark/system theme
- Offline, slow, intermittent, and captive network
- No Google Mobile Services
- TalkBack, largest text, reduced motion, and switch access
- Myket installed/outdated/unavailable and account purchase variants

### Performance Targets

- Cold start should feel immediate on a representative mid-range device; establish and measure a numeric baseline in profiling
- Today screen should render from local data without waiting for network
- Scrolling should remain smooth with thousands of completed items through pagination/virtualization
- Avoid unnecessary wakeups and background battery use
- Keep release download size controlled and document large dependencies/assets
- Zero known crashes, ANRs, data-loss defects, or billing blockers at release

## 21. Myket Release Package

Before submission, verify current official Myket requirements rather than relying on old blog posts. Prepare:

- Signed release AAB/APK in the format currently accepted by Myket
- Secure upload/signing key process and documented recovery plan
- Unique checked package name
- Correct target SDK, 64-bit support, and release shrinking/obfuscation with tested mapping retention
- Persian app title, short description, full description, keywords, category, age/content rating, privacy policy URL, terms URL, support email, and support website
- High-quality launcher icon, feature graphic if required, and real screenshots from the final app; no fake system UI or misleading premium claims
- Screenshot set covering Today, Persian calendar, habits, routine, insights, and premium
- Permission declarations and explanations
- Billing product configuration and reviewer/test instructions
- Version name/code strategy, changelog template, staged rollout, rollback plan, crash monitoring, and post-release support runbook
- Confirm that all premium claims shown in listing are actually implemented

Suggested short store description:

`کارها، عادت‌ها و برنامه روزانه‌ات را با تقویم شمسی در یک روال ساده مدیریت کن.`

Suggested full-description opening:

`روال یک برنامه‌ریز فارسی برای مدیریت کارها، عادت‌ها و زمان است. برنامه امروزت را سریع بچین، یادآور دقیق بگذار، روال‌های تکرارشونده بساز و پیشرفتت را بدون پیچیدگی دنبال کن.`

Do not claim “best,” “number one,” guaranteed productivity, guaranteed earnings, medical outcomes, or unverified user counts.

## 22. Delivery Plan

Work in releaseable vertical slices. Do not attempt every feature as disconnected scaffolding.

### Milestone 0: Validation

- Verified competitor audit, user interviews/usability tasks, name/trademark/store search, product assumptions, and clickable RTL prototype
- Test the prototype with at least five target users before locking navigation

### Milestone 1: Publishable MVP

- Guest/local onboarding
- Today, Inbox, basic tasks, projects, Jalali agenda, basic recurrence, reminders
- Two habits, basic focus timer, free limits
- Login/OTP, account/settings/privacy/support
- Myket monthly premium purchase, server verification, entitlement, restore, and expiry
- Production backend/admin minimum, monitoring, tests, store assets

### Milestone 2: Premium Value

- Cloud sync, full calendar, advanced recurrence, routines, advanced habits, insights, weekly review, exports, templates, and widgets

### Milestone 3: Differentiation

- Time blocking, attachments, dependencies, device calendar integration, explainable smart planning, deeper admin/growth tooling

Use feature flags for unfinished milestone features. Never expose a nonfunctional control in production.

## 23. Required Repository Deliverables

- `apps/mobile` Flutter app
- `apps/admin` Next.js admin
- `services/api` NestJS API and workers
- `packages/contracts` API/domain contracts where useful
- Infrastructure and Docker development files
- Database schema and migrations
- OpenAPI document
- Architecture decision records for local-first sync, Jalali handling, reminder scheduling, billing, and encryption
- Persian UX copy catalog
- Semantic design tokens and component documentation
- Test fixtures and automated test suites
- Privacy/terms drafts marked for legal review
- Myket release checklist and store copy/assets specification
- Root README with one-command local setup, environment setup, test/build commands, and deployment overview

## 24. Definition of Done

A feature is done only when:

- It works with real persistence/API behavior and no fake production data.
- Happy, empty, loading, offline, permission-denied, validation, and failure paths are designed.
- RTL, Jalali dates, Persian text, Persian/Latin digits, light/dark mode, large text, TalkBack, and Android back behavior are verified where relevant.
- Free limits and premium entitlement are enforced consistently without data loss.
- Analytics are privacy-safe and error monitoring is actionable.
- Unit/widget/integration tests cover critical behavior.
- Security and privacy implications are documented.
- Product copy is polished Persian.
- The implementation passes formatting, static analysis, tests, release build, and smoke tests on a physical Android device.

## 25. Final Execution Instructions

Start by delivering these artifacts in order:

1. Verified discovery report and assumptions, including the هفتار audit or a clearly marked inability to verify it
2. Product requirements summary and free/premium matrix
3. User flows and information architecture
4. Wireframes for all MVP states in RTL
5. Visual design system with measured contrast and component states
6. Technical architecture, schema, sync design, reminder design, billing sequence, threat model, and milestone plan
7. Working Milestone 1 code with tests
8. Staging deployment and end-to-end verification report
9. Myket release candidate and submission checklist

At every stage, prefer the smallest reliable implementation that creates a coherent product. Do not add features merely to make the list longer. Reliability, Persian date correctness, reminder correctness, billing integrity, privacy, and daily usability have priority over novelty.

Do not promise that the app will be approved by Myket or make money. Instead, build and measure a compliant product with clear premium value, then use retention, conversion, support, and refund data to improve it.
