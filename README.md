# rencontre-muslimenfrance

Standalone dating/matchmaking SPA extracted from the muslimenfrance monolith —
own Supabase project, own schema, own UI/admin, own backend, Supabase
Realtime messaging, Supabase Storage (private photos), Resend email, Stripe
subscriptions with a trial period. See the project plan for the full
architecture and rationale.

## Stack

- **apps/web** — Vite + React Router 8 in SPA mode (`ssr: false`), TypeScript,
  Tailwind CSS 4. Builds to static assets (`apps/web/build/client`) —
  deployable to any static host (not Vercel; host TBD).
- **apps/api** — Node.js + Fastify, self-hosted on the same VPS/server as
  muslimenfrance (not Supabase Edge Functions — a deliberate choice to keep
  the whole privileged backend under our own hosting). Holds every secret
  (`SUPABASE_SECRET_KEY`, Stripe/Resend credentials once those
  phases land) and exposes one JSON route per privileged operation. See
  `apps/api/src/app.ts` for the route inventory as it grows.
- **packages/shared** — Zod validation schemas and generated DB types, shared
  between the SPA and the API (no build step, plain TS).
- **supabase** — schema migrations (`supabase/migrations`, via the Supabase
  CLI) and RPCs. No Supabase Edge Functions — privileged logic lives in
  `apps/api` instead.
- **scripts/migration** — one-off data migration from the old monolith's
  Supabase project into this one (Phase 10).

## Getting started

```bash
npm install
cp apps/web/.env.example apps/web/.env.local   # fill in the new Supabase project's URL/publishable key
cp apps/api/.env.example apps/api/.env         # fill in the same project's URL/publishable+secret key
npm run dev                                    # runs web (:5173) + api (:8787) together
```

Run them individually with `npm run dev:web` / `npm run dev:api` if needed.

Push the schema to the real (hosted) Supabase project — no Docker required
for this, only for the full local emulation (`supabase start`), which this
project doesn't use:

```bash
supabase login
supabase link --project-ref <your-project-ref>
supabase db push
supabase gen types typescript --linked > packages/shared/src/types/db.ts
```

## Status

See [PROJECT_STATUS.md](./PROJECT_STATUS.md) for what's built, what's
deliberately deferred, and where to look for each piece — kept up to date
as the project progresses rather than duplicated here.

## Profile origins and languages

Profiles support up to 10 origin countries (`origin_country_codes`) and up to 10
spoken languages. New language choices use the shared catalog in
`packages/shared/src/constants/languages.ts`: stable codes are stored and French
labels are displayed in both profile editing and discovery filters.

Apply `supabase/migrations/20261205100000_profile_origins_and_languages.sql`
before deploying the updated API/web build. It backfills the existing country,
normalizes recognized language names/codes, and preserves unrecognized historic
language entries. Owners can retain or remove those entries; new arbitrary
language values are rejected by the database. The legacy scalar origin column
and search argument remain supported for older clients.

Discovery matches **any selected country** and **any selected language**, with
**AND between the groups**. Empty lists disable the corresponding filter.
Selections use repeated URL parameters and survive refresh/sharing; existing
`originCountryCode` bookmarks still work.

When extending the language catalog, update the shared labels/aliases and add a
new SQL migration updating the normalization/validation map. Run the culture
contract tests and database integration tests so older data remains searchable.

## Native mobile application

The Flutter Android/iOS foundation is in [`mobile/`](mobile/README.md), with email
OTP, French/English/Arabic localization, RTL, light/dark/system appearance,
profile onboarding and filtered discovery on the existing backend. See the
[mobile README](mobile/README.md) for configuration and run commands and the
[implementation plan](mobile/FLUTTER_IMPLEMENTATION_PLAN.md) for the remaining work.

## Email authentication

Web and Flutter use emailed verification codes (OTP) only. Both call Supabase
`signInWithOtp` followed by `verifyOtp` with type `email`; accounts and existing
sessions are unchanged.

Use [`supabase/templates/magic_link.html`](supabase/templates/magic_link.html)
for the hosted **Magic Link** and **Confirm Signup** email templates. It contains
`{{ .Token }}` and no login link. The local Supabase config already uses this file
for both templates. Hosted templates must be updated separately from SQL
migrations, alongside deployment of the new web login.

Both clients accept 6–10 digit codes and let Supabase validate the exact code.
No client OTP length setting is needed. Match `VITE_AUTH_OTP_RESEND_SECONDS` on
web and `OTP_RESEND_SECONDS` on mobile to the server cooldown (default: 60 seconds).
Server rate limits and expiry remain authoritative. Web no longer automatically exchanges URL tokens;
old `/auth/verify` URLs lead to a fresh-code request with a safe internal redirect.

Run `npm run test:web` for the mocked web authentication regression tests; these
do not send email or modify hosted accounts.
