# RecruitFlow

RecruitFlow is a React + Vite recruitment platform with public job browsing, job details, applications, and recruiter/candidate workspaces. The browser app uses Supabase Auth and Postgres when configured. Database access is limited by the included Row Level Security migration.

## Delivery status

The repository contains candidate, recruiter, and administrator interfaces, but hosted database behavior has not been verified. The SQL in `supabase/migrations/` and `supabase/proposals/` must be compared with an isolated staging schema before release. Phase 2 proposals are not applied by this application or by Netlify. The administrator interface depends on the Phase 2 functions and policies.

See [PROJECT_COMPLETION_TRACKER.md](PROJECT_COMPLETION_TRACKER.md) for verified checks and blockers, and the handover and deployment documents below for operational details.

## Project origin

RecruitFlow originated as a recruitment learning project focused on React, UI/UX design and practical recruitment workflows. The repository later expanded to the implementation and database setup documented below. This README describes the current implementation and should be used for setup and deployment instructions.

## Environment setup

The Vite config reads environment variables from `src/.env.local` in this workspace. Keep the values private and add these names there:

```dotenv
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

The publishable key is intended for browser use; never put a database password or service-role/secret key in a `VITE_` variable. Restart Vite after changing environment values. Do not commit `.env.local`.

Install dependencies and run the app:

```sh
npm install
npm run dev
```

## Database setup

Before applying database changes to an existing Supabase project:

1. Confirm that the project has a recoverable backup.
2. Inspect the live schema, migration history, RLS policies, grants, functions, triggers, constraints and indexes.
3. Compare the live database with the checked-in migration files.
4. Use a reviewed migration plan and an isolated staging database before any approved production migration.

The files `supabase/migrations/202610120001_recruitflow.sql` and `supabase/migrations/202611290002_completion.sql` define the project baseline. Migration 1 was reported successful in the new disposable staging project and its resulting objects were read-only compared with the file; its private execution provenance record and independent review remain pending. Migration 2 has not been executed or authorized. No production migration is claimed.

The files under `supabase/proposals/` are staging-only migration drafts for application withdrawal and multi-role administration. They are not part of the normal migration runner and must not be applied until each draft is reviewed against the reconciled live schema.

Auth signup creates a candidate profile through a database trigger. A requested recruiter account type from the browser is metadata and never grants recruiter privileges. Recruiter authorization must be performed through an approved, administrator-controlled authorization process; do not grant privileges directly through a public route or client-side role update.

The unique constraint on `(job_id, candidate_id)` prevents duplicate applications in the database.

The migration grants public users read access only to open job listings. Recruiters can manage only their own listings and review applications for those jobs. Candidates can apply to open jobs and read only their own applications. Policies and grants intentionally limit writes; do not disable RLS or expose a service key to bypass them.

## Authentication configuration

In Supabase Dashboard → Authentication → URL Configuration, set the Site URL to the deployed app origin and add the local development URL (normally `http://localhost:5173`) and deployed origin to the allowed redirect URLs. Choose whether email confirmation is enabled in Supabase Auth settings. With confirmation enabled, signup displays a confirmation message and the user must confirm before signing in.

## Deploy

1. Configure `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in the hosting provider’s build environment.
2. Run `npm run build`; publish the generated `dist` directory.
3. Configure SPA history fallback to serve `index.html` for client routes. The repo includes `public/_redirects` for hosts that support Netlify redirect rules.
4. Set the deployed origin in Supabase Auth URL Configuration and verify the migration and RLS policies in the target Supabase project.

The clean staging project has not passed the combined baseline gate. Do not assume that a reported Migration 1 execution means the remaining baseline migration or Phase 2 proposals are installed. See [database migration status](DATABASE_MIGRATION_STATUS.md) and the [completion tracker](PROJECT_COMPLETION_TRACKER.md).

### Existing browser demo data

The previous `recruitflow-demo-v1` localStorage records are left untouched, but the app no longer reads or writes them. They have no trustworthy account ownership information, so they are not automatically imported into Supabase. Export or review those records from the same browser before clearing browser storage; database records created after setup are associated with authenticated account IDs.

## Checks

```sh
npm run build
npm run lint
npm test
```

More complete acceptance status is recorded in [TESTING_REPORT.md](TESTING_REPORT.md). Current local unit tests, lint, and build pass. Real Supabase flows, end-to-end browser tests, and production deployment checks remain unverified.

## Project documentation

- [Project roadmap](PROJECT_ROADMAP.md)
- [Project history](PROJECT_HISTORY.md)
- [System architecture](SYSTEM_ARCHITECTURE.md)
- [Database documentation](DATABASE_DOCUMENTATION.md)
- [Security documentation](SECURITY_DOCUMENTATION.md)
- [Deployment guide](DEPLOYMENT_GUIDE.md)
- [Testing report](TESTING_REPORT.md)
- [Candidate and recruiter guide](CLIENT_USER_GUIDE.md)
- [Administrator guide](ADMIN_GUIDE.md)
- [Maintenance guide](MAINTENANCE_GUIDE.md)
- [Handover checklist](HANDOVER_CHECKLIST.md)
- [Production readiness](PRODUCTION_READINESS.md)
- [Database migration status](DATABASE_MIGRATION_STATUS.md)
- [SEO guide](SEO_GUIDE.md)
