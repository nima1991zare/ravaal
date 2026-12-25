# Ravaal (روال) — earlier monorepo (Myket/TODO)

An earlier/parallel scaffold of the **Ravaal** Persian health platform (see the more
developed version in `Projects/Myket/cal`). Monorepo with `apps/` (admin, api, mobile),
`packages/`, `infra/`, `docs/`, driven by `RAVAAL_MASTER_PROMPT.md`.

## Built with
- `apps/admin` — Next.js RTL admin. `apps/api` — NestJS REST API (Dockerized). `apps/mobile` — Flutter Android app. `infra/docker-compose.yml` for the backing services.

## How to run
Per app: Flutter (`cd apps/mobile && flutter pub get && flutter run`), API (`cd apps/api && npm install && npm run start:dev`), admin (`cd apps/admin && npm install && npm run dev`). Shared infra via `infra/docker-compose.yml`.

## How to change / what not to touch
- Logic lives per `apps/*` and in `packages/`. `RAVAAL_MASTER_PROMPT.md` is the product spec.
- **Do NOT** commit signing keys / OTP creds; ignore `node_modules/`, `.next/`, `.dart_tool/`, `dist/`.
- ⚠️ This overlaps with `Projects/Myket/cal` (also Ravaal) — decide which is the source of truth before building further; `cal` looks the newer one.

---

### Built by Nima Zare

**Nima Zare** — Full-Stack Developer & Product Builder · Shiraz, Iran · remote worldwide

- Portfolio: [nimabuild.podu.dev](https://nimabuild.podu.dev/)
- GitHub: [@nima1991zare](https://github.com/nima1991zare)
- LinkedIn: [nima-zare-dev](https://www.linkedin.com/in/nima-zare-dev/)
- Email: nima1991zare@gmail.com
