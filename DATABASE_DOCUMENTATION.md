# Database Documentation

## Repository baseline

The baseline SQL is in:

1. `supabase/migrations/202610120001_recruitflow.sql`
2. `supabase/migrations/202611290002_completion.sql`

The documented baseline includes `profiles`, `jobs`, and `applications`, with Auth-linked profile ownership, recruiter-owned jobs, candidate-owned applications, and a unique `(job_id, candidate_id)` application constraint. The migrations define the baseline RLS and workflow. The files existing in Git do not prove they ran in a hosted project.

## Staged proposals

- `202612210001_application_withdrawal.sql` proposes a retained `withdrawn` status, guarded status transitions, and a candidate withdrawal RPC.
- `202612210002_multi_role_admin.sql` proposes `user_roles`, `recruiter_requests`, `admin_audit_log`, account status, membership-aware RLS, and admin/recruiter RPCs.
- `202612210003_initial_admin_bootstrap.sql` is a separate owner-run one-time bootstrap script with a placeholder UUID. It is not a public signup or browser operation.

These are staging proposals. They have not been confirmed against production and must not be run there as-is.

## Expected access model

- Public users may read open job listings.
- Candidates may create applications for themselves and read their own application history.
- Recruiters may manage their own jobs and review applications for those jobs.
- Admin operations use explicit database authorization and audit records. Candidate detail access is exposed through targeted RPCs in the proposal.
- Application identity, ownership, status transitions, and duplicate prevention are enforced at the database boundary in the relevant SQL.

## Staging procedure

Use `supabase/STAGING_RUNBOOK.md`, `supabase/STAGING_EXECUTION_PACKAGE.md`, and the read-only/security checks under `supabase/tests/`. Verify exact catalog definitions and transaction outcomes. Preserve staging evidence privately and do not copy account IDs or credentials into this repository.

## Live staging status

Keep the old `RecruitFlow-staging` (`bnwqsltaosggcitnbhrr`) separate from the new `RecruitFlow-staging-clean` (`yuzvfkgwbrtklfdbyvlw`). For the new project, Migration 1 was operator-reported successful and the live catalog was read-only compared with the complete Migration 1 definitions. The migration registry is reported absent/empty. A private operator execution record and independent provenance review remain pending, so Migration 2 is not authorized and the combined baseline is not approved. No database objects were modified in this verification.

See [DATABASE_MIGRATION_STATUS.md](DATABASE_MIGRATION_STATUS.md) and the staging execution package for the evidence requirements. Do not create or repair migration-history records.
