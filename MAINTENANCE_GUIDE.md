# Maintenance Guide

## Local development

Install the lockfile dependencies with `npm ci`, configure the two `VITE_SUPABASE_*` values in an ignored local env file under `src/`, then use `npm run dev`. Do not put privileged Supabase credentials in frontend environment variables.

## Routine checks

Run `npm.cmd run test`, `npm.cmd run lint`, `npm.cmd run build`, and `npm.cmd audit --omit=dev`. Review dependency changes and lockfile diffs. The audit could not reach npm during the latest check, so rerun it with registry connectivity.

## Database maintenance

Keep migrations and proposals under review. Do not replay baseline migrations into an existing database or infer applied state from an empty migration registry. Use the staging runbook and retain backups/recovery evidence. Review RLS, grants, triggers, function ownership/search paths, indexes, and audit behavior.

## Hosting and monitoring

Verify the Netlify branch, build, publish directory, environment variables, deployed commit, and SPA routing during releases. Monitor Supabase Auth, Postgres errors, capacity, and backup status through authorized project access. These production settings were not available for inspection during this task.

## Known limits

No browser end-to-end harness or staging account setup is present in the repository. The live Supabase schema, actual email delivery, npm vulnerability state, GitHub current remote, and current Netlify deployment remain unverified.
