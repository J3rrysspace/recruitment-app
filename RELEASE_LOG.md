# Release Log

## Step 1 — Audit

**Status:** Done (read-only audit; no database access or code changes).

**Evidence**
- Branch: `reconcile-github-history`; worktree is clean and has no staged or unstaged diff.
- `package.json` defines `lint`, `test` (Vitest), and `build`; `npm ci` is available via the lockfile workflow.
- Existing migrations are `202610120001_recruitflow.sql` and `202611290002_completion.sql`. Proposals also include `202612210001_application_withdrawal.sql`, `202612210002_multi_role_admin.sql`, and `202612210003_initial_admin_bootstrap.sql`. No migration was run.
- Frontend Supabase configuration reads `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. Calls reference Auth, `profiles`, `user_roles`, `jobs`, `applications`, `recruiter_requests`, `admin_audit_log`, and RPCs for recruiter/admin operations and withdrawal.
- `.env.local` exists under `src/` but is not tracked; no `.env` file was found in reachable Git history. The only env-like tracked/history path is `src/.env.example`. Values were not read or printed.
- `.github/workflows/ci.yml` already exists and includes the requested triggers, permissions, action versions, npm checks, and audit; its dummy key variable is `VITE_SUPABASE_ANON_KEY`, which does not match the frontend's `VITE_SUPABASE_PUBLISHABLE_KEY`.
- `netlify.toml` currently runs only `npm run build`; it publishes `dist`. A root `_redirects` file exists at `public/_redirects`.

**Proposed small commit groups**
1. Core first-release UI/data guards and focused tests, excluding withdrawal, multi-role admin, and recruiter approval functionality.
2. Empty-project baseline migration and permission tests, only after the user's read-only database inventory and review.
3. CI environment-name correction and Netlify build/redirect configuration with directly related release documentation.

**Next:** Step 2 approved: commit this audit log only, then fetch/check `origin/main` if needed and merge it into `reconcile-github-history`. Pause and explain any conflicts before resolving them.
