# System Architecture

## Application

- Single-page application built with React 19 and Vite 8.
- React Router provides public job browsing, authentication, candidate, recruiter, and admin routes.
- `AuthProvider` loads the Supabase session, profile, and role memberships. `ProtectedRoute` gates candidate, recruiter, and admin routes.
- `RecruitFlowDataProvider` reads and mutates jobs and applications through the Supabase browser client.
- The browser client is configured only from `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`.

## Data flow

```text
Browser UI -> Supabase Auth / PostgREST / RPC -> PostgreSQL tables, policies, and functions
```

The browser uses the publishable key and the signed-in user's session. PostgreSQL RLS and grants are responsible for authorization. The application must never include a service-role or database password in a browser bundle.

## Routes

Public routes include `/`, `/careers`, `/jobs/:jobId`, `/login`, `/signup`, `/forgot-password`, and `/reset-password`. Protected routes are `/candidate`, `/recruiter`, `/jobs` (recruiter capability), and `/admin`.

## Database deployment boundary

The two files in `supabase/migrations/` describe the legacy baseline. The files in `supabase/proposals/` describe staged withdrawal and multi-role administration changes; they are not automatically applied. Admin UI operations call the proposed, server-authorized RPCs and will report errors if those functions or policies are absent. No hosted schema was available to verify this architecture against a deployed database.

## Hosting

`netlify.toml` builds with `npm run build` and publishes `dist`. `public/_redirects` supplies the SPA fallback. The Vite config loads environment variables from `src/`. The deployed commit and Netlify environment were not accessible for verification during this task.
