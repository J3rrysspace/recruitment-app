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

## Step 2 — Commit and merge

**Status:** Done.

**Evidence**
- Committed only this audit log as `fe914f5` (`docs: record first release audit`).
- Verified `origin/main` exists and is current at `eeaba11`.
- Merged `origin/main` into `reconcile-github-history` as `1c74e08`; merge completed without conflicts.
- Worktree was clean after the merge.
- `npm run lint`, `npm test` (4 files / 15 tests), and `npm run build` all passed when run as `npm.cmd`. PowerShell initially blocked the `npm.ps1` shim under the machine execution policy; no policy setting was changed.

**Next at completion:** Step 3 (recorded below).

## Step 3 — CI workflow

**Status:** Done.

**Evidence**
- `.github/workflows/ci.yml` already had the requested pull request/push triggers, `ubuntu-latest`, read-only contents permission, checkout/setup-node v7, npm cache, and npm ci/lint/test/build/audit commands.
- Corrected its dummy key variable to `VITE_SUPABASE_PUBLISHABLE_KEY`, matching `src/lib/supabaseClient.js`.
- `npm audit --audit-level=high` passed with zero vulnerabilities.
- Searched test sources for Supabase client/network calls; no matches were found.

**Next at completion:** Step 4 (recorded below).

## Step 4 — Deferred features

**Status:** Done.

**Evidence**
- Removed withdrawal and recruiter-access-request controls and RPC calls from the candidate dashboard/data provider.
- Login/profile role handling now uses only the profile's single `candidate` or `recruiter` role; removed `user_roles` reads and multi-role/admin routing.
- Removed the `/admin` route and replaced the unused admin page with a no-data placeholder; removed admin-only database table/RPC calls from the application.
- Updated signup copy so it no longer promises recruiter approval.
- Added role/destination tests rejecting admin and unsupported roles.
- `npm run lint`, `npm test` (4 files / 12 tests), and `npm run build` passed via `npm.cmd`.
- Search of active `src` code found no withdrawal action/RPC, recruiter request, multi-role table, admin route, or admin RPC references. Read-only normalization of any legacy `withdrawn` status remains; it does not enable withdrawal.

**Next:** Await approval for Step 5 (provide read-only SQL for the user's project inventory).

## Step 5 — Database inventory query

**Status:** Done; no database was accessed.

**Evidence**
- Added [audit_release_inventory.sql](./supabase/audit_release_inventory.sql), containing SELECT-only queries for tables/RLS, policies, user-defined routines, non-internal triggers, and table/column/routine/schema grants.
- No migration was applied and no database query was executed by this session.

**Next:** User runs the SQL against the intended Supabase project and pastes the results. Step 6 depends on that inventory; do not draft/apply a baseline migration until it is available.

## Release readiness attempt — 2027-01-01

**Stage 1 status:** Done.

**Evidence**
- Refreshed `origin/main`; it remains `eeaba11`. It is already the second parent of merge commit `1c74e08`, with no conflicts.
- Committed the existing first-release work as `64e2623` (`feat: prepare RecruitFlow first release`). No push or merge to `main` was performed.
- `npm.cmd run lint`, `npm.cmd test` (4 files / 12 tests), and `npm.cmd run build` passed at 08:16 WAT. An earlier `npm.cmd audit --audit-level=high` returned zero vulnerabilities.
- Worktree was clean immediately after the commit.

**Stages 2–4 status:** Not release-ready / untested.
- The repository does not contain `harden_application_insert_and_job_delete`; current `202611290002_completion.sql` normalizes new applications to `pending`, not `submitted`.
- `netlify.toml` still runs only `npm run build`. `public/_redirects` has explicit SPA routes, including a stale `/admin` route.
- Production/preview environment variables and Supabase Auth redirect allow-list were not inspected or changed. The app constructs password-reset redirect URLs from the current origin plus `/reset-password`.
- No Deploy Preview was created or tested; no test users or applications were created. Cross-account permissions, draft/closed application rejection, auth emails/reset, and mobile behavior remain untested.
- No production database/auth changes, backup, migration, production environment change, push, merge to `main`, or deployment occurred.

**Stage 5 status:** NO-GO. The 07:00 WAT change cutoff and 07:30 WAT report deadline had already passed when this readiness attempt began. Do not release from this state.

**Next:** Stop release work. Before resuming, obtain the exact staging migration SQL and verify production/staging settings; then get explicit approval before any production database/auth/environment changes, merging to `main`, or production deployment.

## Follow-up — migration and application statuses

**Status:** Local changes implemented and validated; no database was accessed.

**Evidence**
- Added `20270101070833_harden_application_insert_and_job_delete.sql` with the exact requested policy check and `REVOKE DELETE`. It was not applied.
- Moved `202611290002_completion.sql` to `supabase/proposals`; it was not applied. `202612210001` and `202612210002` remain proposals and were not run.
- Updated app status labels, candidate/recruiter filters, transitions, and database serialization to the existing `submitted`, `under_review`, `interview`, `offer`, and `rejected` values. The only active-source `pending` string is a negative test verifying that legacy `pending` is rejected; pending references in proposal SQL are inactive.
- Audited app data calls against the baseline migration: active app code uses Auth and `profiles`, `jobs`, and `applications`; no admin route, admin import, unsupported role table, or admin RPC remains. `/admin` falls through to `NotFound`.
- Updated `netlify.toml` to run lint, tests, and build. Added Deploy Preview-only staging Supabase URL and publishable key; no production context was changed. Netlify environment API writes returned 403, so the values are configured in repo context instead.
- `npm.cmd run lint`, `npm.cmd test` (4 files / 11 tests), and `npm.cmd run build` passed at 08:38 WAT.

**Next:** Commit these changes, push the feature branch, open a PR, inspect CI, then create and test its Deploy Preview. Production remains untouched.

## Follow-up — feature branch publication

**Status:** Commit and push done; PR/CI/preview awaiting GitHub browser authentication.

**Evidence**
- Changes are committed as `19076a8` (`fix: align release with existing application schema`) and pushed to `reconcile-github-history`.
- The Git remote reported the repository moved to `J3rrysspace/recruitment-app`; the pushed branch ref was verified at the new commit.
- Netlify environment-variable API writes for the Deploy Preview context returned 403. The Deploy Preview staging URL and publishable key are instead declared in `netlify.toml`; production context was not changed.
- The GitHub compare page is available at `https://github.com/J3rrysspace/recruitment-app/compare/main...reconcile-github-history`, but its page requires GitHub sign-in. No PR was opened, so no GitHub CI run or Netlify Deploy Preview exists yet.
- No production Supabase, Auth, Netlify production variables, production deployment, or merge to `main` was performed.

**Next:** Opened PR #2 and checked CI; see the pull request and preview check below.

## Pull request and preview check — 2027-01-01

**Status:** PR open and GitHub CI passed; Deploy Preview not created.

**Evidence**
- Opened [PR #2](https://github.com/J3rrysspace/recruitment-app/pull/2) from `reconcile-github-history` to `main` at head commit `881bb65`.
- GitHub `verify` check completed successfully. The `Supabase Preview` check was skipped.
- Netlify's Deploys page returned only the existing ready production deploy from 2026-10-12; there is no Deploy Preview or branch deploy for this PR and no preview URL to test.
- Netlify project settings show the repository is **Not linked** and the last deployment was from Netlify Drop. Auto publishing is on. Linking the repository may trigger a production deployment.
- No acceptance tests were run. Staging environment configuration is not verified in a built preview.
- No production database/auth/environment changes, merge to `main`, or production deployment occurred.

**Next:** The user approved linking with production risk; see the Netlify repository connection entry below.

## Netlify repository connection — 2027-01-01

**Status:** Repository linked after the user's explicit approval; production `main` deploy completed; PR preview still missing.

**Evidence**
- Linked the existing Netlify project to `J3rrysspace/recruitment-app`. Netlify confirms `main` is the production branch, branch deploys are limited to production, and Deploy Previews are enabled for pull requests.
- As warned in the approval request, linking triggered a production deploy from `main` at `eeaba11` (deploy `6b3762ac0086c32e917e411a`); Netlify reports it ready. The production domain now serves that `main` deploy.
- The feature PR remains open at `662c76a`; its GitHub `verify` check passed and `Supabase Preview` was skipped. Netlify still lists no Deploy Preview for PR #2.
- No merge, database migration, auth change, or production environment-variable change occurred.

**Next:** The PR Deploy Preview is now ready; see the partial acceptance entry below.

## Deploy Preview and partial acceptance — 2027-01-01

**Status:** Preview ready and staging target verified; public/read-only checks passed; authenticated acceptance is blocked on staging test accounts.

**Evidence**
- The immutable preview build tested was `https://6b3764a7c9fc5f4907210ae1--silver-llama-a7f816.netlify.app/` at commit `f604da8`. The current PR alias `https://deploy-preview-2--silver-llama-a7f816.netlify.app/` is also ready after the subsequent log-only commit.
- Inspected the emitted app bundle without displaying keys: it contains the staging Supabase project URL and not the production project URL.
- Preview landing page and public careers page loaded. Careers currently shows zero open roles.
- As a logged-out visitor, `/candidate` redirected to `/login`; `/admin` rendered the not-found page. The password-reset form loaded.
- At a 390x844 viewport, careers and signup pages had no horizontal overflow.
- Signup UI only creates candidate accounts. A test signup using a reserved `example.com` address was rejected as invalid. A subsequent staging signup was accepted, but the preview displayed a required email-confirmation notice and said the profile is created after confirmation; that test account is pending confirmation. Staging Auth logs contain a `confirmation` mail event with no reported error code, but do not confirm delivery. A second signup attempt returned HTTP 429 `email rate limit exceeded`; no second account was created. No Auth settings were changed; no job/application records were created. This contradicts the earlier expectation that staging auto-confirms. Login completion and all recruiter/job/application/permission/status flows remain untested.
- GitHub `verify` passed for `f604da8`; Netlify reports the Deploy Preview ready.
- Netlify also published `main` commit `eeaba11` to production after the user's explicit approval to link the repository with production risk. No database migration, merge, auth change, or production environment-variable change occurred.

**Next:** Check the pending test inbox and spam folder, and wait for or resolve the staging email rate limit before any further signup attempts. Then prepare the remaining staging accounts; public signup creates candidates only, and recruiter fixtures must be promoted through the staging admin process. Do not use production accounts or data.

## Release readiness recheck — 2027-01-01

**Decision:** NO-GO for release; continue to hold production.

**Decisions**
- Keep the requested core-only scope and the five supported application statuses. Unsupported `pending` is not restored.
- Keep `202611290002_completion.sql` under `supabase/proposals`; do not apply it or any other migration.
- Do not create additional staging accounts while the existing account is unconfirmed and the staging email limit is unresolved. Do not alter Auth settings or use production accounts/data.
- Do not merge to `main`, run production database operations, or deploy production without the user's explicit `GO`.

**Verified**
- The worktree was clean before this log update; branch `reconcile-github-history` was at `cfe8477`, tracking its remote. PR #2 remains open.
- `supabase/migrations/20270101070833_harden_application_insert_and_job_delete.sql` exists with the requested `submitted` insert check and authenticated job-delete revoke. It has not been applied by this session.
- `netlify.toml` runs `npm run lint && npm test && npm run build`.
- Local validation passed: lint; Vitest (4 files, 11 tests); production build.
- The PR's GitHub `verify` check passed. Netlify reports the PR Deploy Preview ready at `https://deploy-preview-2--silver-llama-a7f816.netlify.app/`, built from `cfe8477` before this log-only update.
- Preview landing, careers, signup, login, and password recovery pages loaded. Careers reports zero open roles. A logged-out visit to `/candidate` redirected to login.

**Test count explanation**
- The earlier 15-to-12 change came from dropping three tests covering multi-role membership behavior when the app was narrowed to candidate/recruiter profile roles. They were replaced by two tests that verify only the profile role grants access; this was a scope removal, not a skipped or weakened test.
- The current total is 11 because the subsequent schema-alignment change also removed one obsolete `withdrawn`-status normalization test. The active suite passes.

**Not verified / blockers**
- Authenticated signup confirmation, login, and password reset could not be completed because the staging test signup remains pending email confirmation and the earlier signup attempts hit the staging email rate limit; no inbox access or confirmation was available.
- Recruiter job create/edit/close/reopen, application submission, and application status updates were not tested. No job or application fixture was created.
- The GitHub `Supabase Preview` check is skipped; no staging database operation was run.
- No production database, production Auth/environment settings, `main` merge, or production deployment was touched in this recheck.

**Next:** Resolve staging test-account confirmation/rate limits and provision a staging recruiter fixture through the approved staging process; then repeat authenticated acceptance before considering GO.
