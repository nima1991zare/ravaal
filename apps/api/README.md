# Ravaal API

NestJS API backed by PostgreSQL and Redis. PostgreSQL migrations are authoritative; schema synchronization is disabled.

## Local setup

1. Create `.env` from `.env.example` and generate every blank secret independently.
2. Start PostgreSQL and Redis.
3. Run `npm ci`, `npm run migration:run`, then `npm run start:dev`.
4. Optionally set all explicit `SEED_ADMIN_*` values and run `npm run seed:dev`. The seed refuses non-development environments.

Swagger is available at `/docs` outside production by default. Liveness is `/health/live`; readiness checks PostgreSQL and Redis at `/health/ready`.

## Safety

- Myket verification is disabled unless server credentials and package name are configured. It never uses a development success adapter.
- The development OTP is returned only from the OTP request response while `NODE_ENV=development`; it is never logged.
- Admin login requires email, password, and a six-digit TOTP at `/v1/admin/auth/login`; admin sessions are separate from user JWTs.
- Run `npm run verify` before release.
