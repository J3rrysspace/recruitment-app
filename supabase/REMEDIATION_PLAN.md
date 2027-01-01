# RecruitFlow database remediation plan

## Purpose

This document describes the staged database work required before any production
migration or deployment. It does not authorize SQL execution.

## Baseline notes requiring re-verification

The following statements were present in the earlier remediation draft. They
were not independently rechecked against Supabase during this local code task.

- Core tables exist: `public.profiles`, `public.jobs`, `public.applications`.
- RLS is enabled on all three core tables.
- FORCE RLS is disabled.
- The old hosted project's migration registry was reported empty. Keep this
  separate from `RecruitFlow-staging-clean` (`yuzvfkgwbrtklfdbyvlw`), where the
  registry was also reported absent/empty after the initial clean inspection.
- The new clean project's Migration 1 execution record and independent
  provenance review are pending; do not infer execution history from catalog
  equivalence alone.
- The completion migration effects are absent.
- `profiles.role` is the only live authorization source.
- `applications.status` defaults to `submitted`.
- Legacy status values are `submitted`, `under_review`, `interview`, `offer`,
  and `rejected`.
- `user_roles`, `recruiter_requests`, and `admin_audit_log` are absent.
- There are 2 candidate profiles, 0 recruiter profiles, 0 jobs, and
  0 applications.

## Migration reconciliation

Before any migration:

1. Export the live schema, policies, grants, functions, triggers, constraints,
   indexes, migration history and aggregate counts.
2. Compare every object in `202610120001_recruitflow.sql` against the live
   database.
3. Confirm exact constraint names and definitions.
4. Confirm exact table and column ACLs.
5. Confirm exact trigger names and enabled states.
6. Confirm exact function signatures, owners and search paths.
7. Do not rerun the initial migration blindly.
8. Do not repair migration history until schema equivalence is proven.

The initial migration should not be rerun if the live objects already match.
It contains `create table if not exists` and `create policy`/`drop trigger`
statements that can fail or alter objects if reapplied without reconciliation.

The completion migration should be treated as a separate forward migration.
It has not been applied based on the verified live status constraint and
application policies.

## Application migration

Use
`supabase/proposals/202612210001_application_withdrawal.sql` as a staging
proposal, after comparing it with the exact live baseline.

Required checks before approval:

- Existing status values and nullability.
- Existing status constraint name.
- Existing insert/update/delete column grants.
- Existing candidate-withdrawal DELETE policy, if it unexpectedly exists.
- Existing normalize-insert trigger.
- Existing recruiter status-update policy.
- Existing application indexes.
- Existing application rows and status distribution.

The approved migration must:

- Normalize legacy statuses to `pending`, `shortlisted`, `rejected`, `hired`.
- Add `withdrawn` only if the staged/live constraint permits it safely.
- Set `pending` as the application default.
- Enforce immutable `job_id` and `candidate_id`.
- Restrict candidate inserts to job, candidate and cover-letter columns.
- Force candidate ownership and pending status in the insert trigger.
- Remove incompatible DELETE-based withdrawal privileges.
- Add a candidate-only withdrawal RPC.
- Preserve application history with restrictive job/profile foreign keys.
- Restrict recruiters to their own jobs.
- Restrict recruiter status transitions.
- Preserve application history.

## Multi-role migration

Use
`supabase/proposals/202612210002_multi_role_admin.sql` as a staging proposal.

It must be reviewed for:

- Exact live constraint names.
- Existing policy names and expressions.
- Existing role helper functions.
- Table/column grants on all four relevant roles.
- RLS recursion and trigger recursion.
- Role synchronization behavior.
- Admin and recruiter membership precedence.
- Last-active-Admin suspension protection.
- Append-only audit behavior.
- Supabase Auth ban/unban separation.

The initial Admin is not auto-provisioned by the migration.

## Initial Admin bootstrap

Use
`supabase/proposals/202612210003_initial_admin_bootstrap.sql` only after:

1. The multi-role migration is approved and applied in staging.
2. The exact Auth account has been verified.
3. The exact Auth UUID has been compared with the desired profile.
4. The account is active and email-confirmed.
5. The owner has authorized the bootstrap.

The bootstrap must insert:

- `candidate`
- `recruiter`
- `admin`

It must not be exposed as a public or authenticated-user RPC.

## Rollback

Before production changes:

- Back up the production database.
- Verify backup restore in an isolated environment.
- Preserve existing user profiles and application data.
- Retain audit records even if application schema rollback is needed.
- Keep migration files versioned and forward-fixable.
- Do not use `DROP TABLE` or destructive cleanup for routine rollback.

Application migration rollback requires restoring the approved status constraint
and policies, not simply deleting new tables.

Multi-role rollback requires preserving `user_roles`, recruiter requests and
audit records, restoring legacy `profiles.role` mappings deliberately, and
coordinating a frontend rollback.

## Staging test order

1. Reconcile core schema and migration baseline.
2. Apply withdrawal proposal in staging.
3. Apply multi-role proposal in staging.
4. Run the owner-only initial Admin bootstrap for the verified staging UUID;
   rerun for the same UUID to confirm idempotence and try a different UUID to
   confirm duplicate provisioning is rejected.
5. Run `supabase/tests/staging_security_test.sql` in a disposable staging
   transaction.
6. Test rejected recruiter-request cooldown and role-escalation attempts.
7. Test final active-Admin suspension protection.
8. Test existing users, legacy profiles and migration audit entries.
9. Verify backup/restore.

No SQL in these proposals has been executed.
