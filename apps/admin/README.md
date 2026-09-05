# Ravaal Admin

Persian RTL operations panel for Ravaal. The browser only talks to same-origin route handlers; the backend access token is stored in a short-lived, `HttpOnly`, `SameSite=Strict` cookie.

## Configuration

Copy `.env.example` to `.env.local` and set `API_BASE_URL` to the API origin. Development uses the API at `http://localhost:3000` and this Next app at `http://localhost:3001`. The panel uses only the canonical `/v1/admin` contract and requires explicit effective permissions from `/v1/admin/auth/me`.

## Commands

```sh
npm run lint
npm test
npm run build
```

The included role map controls navigation visibility only. Every backend endpoint must independently authenticate, authorize, validate, rate-limit, and audit requests.
