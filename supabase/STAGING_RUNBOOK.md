# RecruitFlow disposable Supabase staging runbook

This runbook is for validating the Phase 2 proposals in an isolated Supabase
project. It does not authorize production changes. Do not use production data,
credentials, project references, or production SQL Editor tabs during this
procedure. Dashboard SQL Editor is permitted for staging baseline migrations
only under the operator record and gates below.

## Expected legacy baseline

The repository does not contain `supabase/config.toml` or a captured hosted
schema. The documented baseline is therefore the schema assembled by the two
existing legacy migrations, which must still be compared with the target
staging project:

1. `supabase/migrations/202610120001_recruitflow.sql` creates `public.profiles`,
   `public.jobs`, and `public.applications`; their initial RLS policies; the
   `private` helper functions; timestamp triggers; and the
   `auth.users` signup trigger `on_auth_user_created` calling
   `private.handle_new_user()`.
2. `supabase/migrations/202611290002_completion.sql` normalizes application
   statuses to `pending`, `shortlisted`, `rejected`, and `hired`, and adds the
   legacy candidate withdrawal DELETE policy/privilege and insert normalizer.

The proposals also expect Supabase Auth's `auth.users` and `auth.uid()` and the
PostgreSQL roles `anon` and `authenticated`. Proposal 001 accepts the initial
legacy application status vocabulary as well as the normalized vocabulary,
then maps it into the Phase 2 statuses. Proposal 002 expects the profile
`role` constraint and signup trigger to exist. Use the baseline inspection
script to confirm concrete columns, definitions, owners, grants, RLS, and
triggers; do not treat this description as proof of the hosted schema.

The core legacy row shape is `profiles(id, email, full_name, role, created_at,
updated_at)`, `jobs(id, recruiter_id, title, department, location,
employment_type, status, description, created_at, updated_at)`, and
`applications(id, job_id, candidate_id, cover_letter, status, created_at,
updated_at)`. Profile IDs reference Auth users with cascade; job recruiter IDs
reference profiles with restrict; legacy application job and candidate IDs
cascade. Applications have a unique `(job_id, candidate_id)` constraint.
Profile role is initially `candidate` or `recruiter`; job status is `draft`,
`open`, or `closed`; employment type is `Full-time`, `Part-time`, `Contract`,
or `Internship`. Initial application values are `submitted`, `under_review`,
`interview`, `offer`, and `rejected`; after the completion migration they are
`pending`, `shortlisted`, `rejected`, and `hired`. Core tables have RLS enabled
(not forced by these migrations). The baseline inspection output is required
to confirm all additional indexes, policy expressions, and grants.

## Create and identify the disposable project

1. In the Supabase Dashboard, create a new project specifically for this test.
   Give it an unmistakable name such as `RecruitFlow-disposable-staging`, use
   a new project reference, and do not import production data or secrets.
2. Record the displayed project name and project reference in a private test
   note. Before each SQL Editor action, verify the same project reference in
   the Dashboard and in the project URL. Close any production SQL Editor tabs.
3. Restrict Dashboard access to the staging operators. Use staging-only Auth
   accounts and credentials. Do not put keys, passwords, or the project URL
   containing credentials in this repository.
4. For a newly created empty project, establish the repository legacy baseline
   by applying the two legacy migration files above, in timestamp order, once
   in that disposable project. The Dashboard SQL Editor is approved for this
   staging sequence. Submit one exact migration file at a time; retain the
   exact submitted SQL and exact Dashboard result in the private record. Treat
   every SQL error as STOP. These are baseline setup migrations, not the Phase
   2 proposals. Do not replay them into a project whose schema is already
   present. If the staging project's provenance is unclear, stop and reconcile
   evidence; do not replay Migration 1.
5. Before Migration 2, independently verify project name and reference with a
   second authorized operator. Complete and independently review the Migration
   1 execution record, including pre-execution empty inventory, exact submitted
   file and SHA-256, UTC execution time, exact success output, and exact
   post-execution catalog comparison. If a migration registry is unavailable,
   document that fact without creating or repairing one. The absence of a
   registry is neither execution evidence nor a reason to fabricate history.
   Missing, contradictory, or reconstructed evidence means STOP. Do not use the
   combined baseline script as the pre-Migration 2 gate: it expects both legacy
   migrations.
6. After Migration 2, run
   `supabase/tests/staging_baseline_verification.sql` and save the result
   privately. Its automated gate raises on detected catalog mismatches. Its
   manual exact-definition gate intentionally fails by default. Compare each
   listed complete object definition with the cited migrations and catalog
   output, then mark each `operator_verified` value true only in a temporary
   local review copy. Run that copy again; proceed to Phase 2 proposals only
   after it emits `BASELINE PASS`. Keep the checked-in script's manual values
   false. Any unexplained owner, grant, policy, function, trigger, index, or
   constraint difference is a stop condition.

## Current capacity and local alternative

Keep these hosted projects distinct:

- **Old `RecruitFlow-staging` (`bnwqsltaosggcitnbhrr`): BLOCKED.** Its Migration
  1 provenance remains unresolved. Do not use its catalog as provenance.
- **New `RecruitFlow-staging-clean` (`yuzvfkgwbrtklfdbyvlw`):** Migration 1 was
  operator-reported successful and the resulting objects were reported to
  match. The migration registry is reported empty/absent. Migration 2 has not
  been executed and no `BASELINE PASS` exists. The private execution record and
  independent review are pending. Migration 2 remains STOP until that evidence
  is complete and accepted.

The latest read-only MCP catalog query on the configured clean staging
connection showed the three Migration 1 public tables, ten policies, four
current triggers, five private functions, and the original application status
constraint/default. Migration 2's normalizer function/trigger and withdrawal
policy were absent. The migration-list tool returned no application migration
records. No application registry was found in `public` or `private`; the Auth
system's `auth.schema_migrations` is not RecruitFlow history. This does not
restore missing original execution evidence. Browser Dashboard access was not
available to independently verify the project reference in this session.

For either project, catalog equivalence alone cannot establish which SQL was
executed. Do not repair migration history, replay Migration 1, or invent
execution evidence. A registry-free execution record documents the manual
event externally; it does not create Supabase migration history. If the exact
submitted SQL and credible execution/preflight evidence cannot be recovered,
provenance remains unresolved.

A local disposable Supabase environment is a possible alternative only after
the repository has a verified local setup. It is not available as-is: this
repository has no `supabase/config.toml`, Supabase CLI workflow, or Docker
Compose setup. Establish and verify those prerequisites before using local
staging. Then keep the same safety gates: isolated disposable database, legacy
migrations once and in timestamp order, baseline catalog inspection, exact
definition review, and continuation only after `BASELINE PASS`. Do not treat
local validation as proof of hosted project provenance.

## Verify the staging Admin Auth UUID

1. Create a dedicated staging operator through the staging project's Auth
   signup flow. Confirm its email using the staging email flow. Do not use a
   production user or copy an identifier from production.
2. In that same project's Dashboard, open **Authentication → Users** and copy
   the UUID for the confirmed staging account. Separately verify the UUID in
   that row and confirm the email-confirmed indicator. Have a second authorized
   staging operator independently compare the UUID and project reference.
3. After the Phase 2 migrations, verify that the same UUID has an active row in
   `public.profiles`. The bootstrap script independently checks active profile
   status and confirmed Auth email. Replace only the literal
   `<VERIFIED_AUTH_USER_UUID>` in a temporary staging copy of
   `202612210003_initial_admin_bootstrap.sql`; do not save the actual UUID in
   this repository. The provided placeholder is intentionally invalid SQL
   until replaced in that temporary copy.
4. Review the temporary script and confirm its UUID before executing it as the
   staging project owner. Never run the bootstrap against any other project.

## Exact staging execution sequence

Proceed only in the disposable project after all operators verify its
Dashboard project reference:

1. On an empty project only, apply
   `supabase/migrations/202610120001_recruitflow.sql`.
2. Record the exact submission and result and complete the Migration 1
   provenance checkpoint above. Do not continue on missing or contradictory
   evidence.
3. On that same project, apply
   `supabase/migrations/202611290002_completion.sql`.
4. Run the baseline script. Its checked-in manual confirmations are false by
   design, so the first run must stop with `BASELINE FAIL`. Compare the full
   catalog definitions with the cited repository SQL. In a temporary copy,
   mark each manual confirmation true only after an exact review; rerun and
   continue only on `BASELINE PASS`. The automatic checks cover existence,
   required shape/attributes, UUID generation, key constraints, indexes, RLS,
   selected policy structure, grants, helper attributes/ACLs, and trigger
   handlers. The manual gate covers complete definitions that cannot safely be
   matched from static assumptions about PostgreSQL's deparser output.
5. Apply `supabase/proposals/202612210001_application_withdrawal.sql`.
6. Apply `supabase/proposals/202612210002_multi_role_admin.sql`.
7. Create/verify the staging Admin Auth user as described above, substitute the
   verified UUID into a temporary copy, and apply
   `supabase/proposals/202612210003_initial_admin_bootstrap.sql` once.
8. Run `supabase/tests/staging_security_test.sql`. It inserts synthetic Auth
   users and must run only in this disposable project. Confirm its assertions
   complete successfully and its transaction rolls back.
9. Review the staging SQL Editor output and relevant audit results using only
   synthetic IDs. Record failures and PostgreSQL version/project reference in
   the private staging report. Do not use this runbook to promote the SQL to
   production.

## Staging prerequisites and limits

Before each SQL submission, independently confirm the staging project name
and project reference with a second authorized operator. If any Phase 2 table,
policy, function, or trigger appears in the pre-migration inventory, do not
apply proposals over it. Treat it as a partial/previous installation: record
only catalog metadata, determine its provenance and migration history, and
start from a fresh disposable project if the state cannot be fully reconciled.
The Phase 2 inventory intentionally reports existing objects without treating
their absence as a failure; the final PASS applies only to legacy prerequisites.

The project must provide the Supabase Auth schema and `auth.uid()`, allow the
owner to apply SQL and switch to `authenticated` for tests, and have the
baseline tables, constraints, functions, triggers, and policies described
above. The security test directly inserts synthetic rows into `auth.users`,
so the exact Auth table shape and trigger behavior must be compatible. The
baseline script cannot prove migration history where no registry exists, nor
can catalog output establish that the live schema came from the stated files.
PostgreSQL execution in staging remains necessary to validate parsing,
privilege behavior, trigger interactions, and test assertions. The bootstrap
regression blocks in `staging_security_test.sql` duplicate the bootstrap logic;
they do not execute the actual bootstrap proposal.

### Test the actual bootstrap proposal separately

After applying proposals 001 and 002, prepare two temporary copies of
`202612210003_initial_admin_bootstrap.sql` using independently verified,
confirmed and active staging Auth UUIDs A and B. Keep both copies and all
connection details outside the repository. Use only the disposable project and
a transaction-aware PostgreSQL client configured to stop on the first SQL
error (for example, `psql` with `ON_ERROR_STOP=1`); do not put credentials in
the command text or logs.

1. Run the actual file with UUID A. Confirm that A has Candidate, Recruiter,
   and Admin memberships and exactly one `initial_admin_bootstrap` audit row.
2. Run the actual file with UUID A again. It should succeed without changing
   A's memberships or adding another bootstrap audit row.
3. Record the membership and audit state for A and B privately, then run the
   actual file with UUID B. It must fail with the duplicate-Admin exception.
   Its guard runs before membership or audit insertion. With stop-on-error, the
   client exits and closing the failed transaction rolls it back. Reconnect to
   staging and confirm A's state is unchanged, B has no Admin membership, and
   no audit row was added by the rejected attempt.
4. If the client reports the transaction remains open, issue `ROLLBACK` before
   reconnecting or performing the state checks. Treat any other result as a
   staging failure and discard/recreate the disposable project if transaction
   state is unclear.
