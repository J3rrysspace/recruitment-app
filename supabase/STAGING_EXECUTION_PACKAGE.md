# RecruitFlow disposable staging execution package

This package is for one newly created, isolated Supabase project. The baseline
is not approved until the baseline script finishes with `BASELINE PASS`. Never
use production data, project references, Auth users, credentials, or production
SQL Editor tabs.

## Project prerequisites and tools

- Create a new Supabase project with no imported production data and a unique,
  unmistakable staging name and project reference. Restrict access to staging
  operators.
- Supabase Auth must provide `auth.users`, `auth.uid()`, `anon`, and
  `authenticated`. The staging SQL operator must be able to apply owner-level
  DDL, create the legacy schema, and switch to `authenticated` in the security
  test. `gen_random_uuid()` must resolve and be executable as the gate checks.
- Use the Supabase Dashboard to establish project identity and create/confirm
  staging Auth users. The Dashboard SQL Editor is an approved way to apply each
  baseline migration to the verified disposable staging project, one exact
  migration file per submission, using the execution record below. Treat every
  SQL error as STOP. Use PostgreSQL `psql` for the actual bootstrap A/A/B
  sequence with stop-on-error enabled. SQL Editor use is allowed for the
  documented staging workflow; production SQL Editor tabs are prohibited.
- Keep the database password/connection details in a local protected
  credential store or private environment outside the repository. Do not put
  them, UUID A/B, or connection strings in project files, shell history,
  screenshots, or shared logs.
- Before each SQL action, two authorized operators independently verify the
  Dashboard project name and project reference. Close production tabs. If the
  references do not match exactly, stop.

## Current staging availability

Two projects must remain distinct:

- **Old `RecruitFlow-staging` (`bnwqsltaosggcitnbhrr`): BLOCKED.** Its Migration
  1 provenance is unresolved. Do not treat its catalog as provenance or
  continue against it until reconciled under the runbook.
- **New `RecruitFlow-staging-clean` (`yuzvfkgwbrtklfdbyvlw`): Migration 1 is
  operator-reported successful and its resulting objects were reported to
  match Migration 1. The registry is reported absent/empty. The private
  execution record and independent review are still pending; Migration 2 has
  not been executed and no `BASELINE PASS` exists. Keep Migration 2 blocked
  until the Migration 1 provenance checkpoint below is complete.

Latest read-only MCP inspection of the configured clean staging connection
found the Migration 1 public schema (three tables, ten policies, four current
triggers, five private helper functions, and the Migration 1 status check and
default). The Migration 2 normalizer/trigger and withdrawal policy were absent.
`list_migrations` returned an empty list; no application registry table was
found in `public` or `private`. Supabase Auth's `auth.schema_migrations` is an
Auth-internal table and is not RecruitFlow history. This current catalog result
does not establish the original execution event or provenance. Browser access
to independently recheck the Dashboard reference was unavailable in this
session.

For either project, missing registry rows are not proof of execution or
non-execution. Never create, insert, or repair registry records to resolve this
question. A complete private operator execution record can establish an
auditable manual execution trail only when it is supported by the evidence
specified below. Missing, contradictory, or reconstructed evidence is STOP.

This repository is not currently configured for local Supabase staging: it has
no `supabase/config.toml`, Supabase CLI workflow, or Docker Compose setup. A
local disposable environment may be considered only after that setup is
explicitly established and its Auth/database compatibility is verified. It
must use the same ordered migrations, read-only baseline gate, exact-definition
review, and final `BASELINE PASS` requirement below. This note does not itself
authorize SQL execution against the hosted project or a local database.

## Ordered execution

### 1. Create the legacy baseline

On the empty disposable project only, apply these repository migrations once,
in order, through the approved one-file-per-submission procedure:

1. `supabase/migrations/202610120001_recruitflow.sql`
2. `supabase/migrations/202611290002_completion.sql`

**Expected:** both complete successfully and produce the legacy tables,
policies, helpers, triggers, grants, constraints, and indexes described by the
files.

After Migration 1 and before Migration 2, STOP until the Migration 1 execution
record is complete and independently reviewed. It must establish the project
identity, empty pre-execution inventory, exact submitted Migration 1 file,
execution result, and exact post-execution catalog comparison. If no migration
registry is available, record that fact; do not insert or repair history.

**STOP:** any SQL error, unexplained pre-existing application schema, missing
or unknown provenance evidence, or project identity mismatch. Do not replay
either migration to repair a partial run. If the resulting state or execution
evidence is unclear, stop and reconcile it with the project owner; do not
continue to Migration 2.

### 2. Run the baseline catalog gate

Run `supabase/tests/staging_baseline_verification.sql` once. It is a read-only
catalog check. The checked-in manual confirmations are false, so this first
run is expected to end in `BASELINE FAIL` after showing automated mismatches
and manual prerequisites.

**Expected:** all automated checks pass; no unexpected Phase 2 object is
present; the remaining failure notices are only manual exact-definition
checks.

**STOP:** any automated missing/mismatch notice; an unexpected Phase 2 table,
policy, function, or trigger; unknown legacy registry state; or inability to
identify an actual catalog object/definition. Reconcile provenance before
continuing to proposals. The baseline script verifies the combined schema
after both legacy migrations; it does not establish migration execution
provenance.

### 3. Compare full definitions and mark manual confirmations

Privately compare each actual catalog definition emitted by the script against
the cited repository migrations. The complete expected sources are:

- Table columns, types, nullability, defaults, and constraints:
  `202610120001_recruitflow.sql` and `202611290002_completion.sql`.
- Four indexes and all 11 legacy policies: both migration files; compare full
  indexed columns/predicate and full `USING`/`WITH CHECK`, command, and roles.
- Function source, signature, return type, language, volatility, security,
  search path, owner, and ACL: both migration files plus the staging Supabase
  Auth implementation for `auth.uid()`.
- Trigger event configuration, handler, handler definition, and owner: both
  migration files and the Supabase Auth signup trigger.
- Auth table shape/privileges and other environment-specific Auth behavior:
  the target project's catalog and Supabase Auth version.

Use the verification record template below for every manual row in the gate.
Only after exact comparison, mark that row's `operator_verified` value true in
a temporary local copy of the baseline script. Keep the repository copy
unchanged. Run the temporary copy again.

**Expected:** it emits the sole final `BASELINE PASS` after all automated
checks and manual confirmations pass.

**STOP:** any difference, unresolved expected-vs-actual comparison, missing
evidence, or manual row not verified. A printed definition alone is not
verification. Do not mark a group true until every object named by that row
has been checked.

### 4. Apply Phase 2 proposals 001 and 002

These proposals must precede the actual bootstrap test: proposal 002 creates
`public.user_roles`, which the bootstrap file reads and writes. The execution
order follows that SQL dependency.

Apply each file separately, in this order:

1. `supabase/proposals/202612210001_application_withdrawal.sql`
2. `supabase/proposals/202612210002_multi_role_admin.sql`

**Expected:** each finishes successfully; the second creates the multi-role
tables, policies, functions, and triggers.

**STOP:** any error, unexpected pre-existing object, or partial transaction.
Do not continue to bootstrap. If the client leaves a transaction aborted,
issue `ROLLBACK` on that same connection. Reconnect and inspect catalog state
before retrying; do not blindly rerun a partially applied proposal.

### 5. Test the actual bootstrap file with UUID A, A, then B

Create two confirmed, active staging Auth accounts and independently verify
their UUIDs in the staging Dashboard. Call them A and B in private notes. A is
the intended initial Admin; B is a separate eligible account. Prepare temporary
copies of the actual
`supabase/proposals/202612210003_initial_admin_bootstrap.sql`, substituting A
or B only in the temporary copy. Use `psql` with `ON_ERROR_STOP=1`, connected
only to this disposable project's database. Do not paste credentials into the
command line or save the temporary files in the repository.

1. Run the actual file with A. **Expected:** success; A has Candidate,
   Recruiter, and Admin memberships; one `initial_admin_bootstrap` audit row.
2. Snapshot A's memberships and bootstrap audit count, then run the same file
   with A again. **Expected:** success and no additional membership or
   bootstrap audit row.
3. Snapshot A and B memberships and relevant audit counts. Run the actual file
   with B. **Expected:** the duplicate-Admin exception before any insert.
   `psql` stops on the error and disconnects; PostgreSQL rolls back the open
   transaction. Reconnect, then verify A is unchanged, B has no Admin
   membership, and no audit row was added by the rejected attempt.

**STOP:** wrong error, unexpected success, changed A state, B Admin membership,
or changed audit state. If the client remains connected with an aborted
transaction, issue `ROLLBACK` before reconnecting or checking persisted state.
If transaction completion is unclear, discard and recreate the disposable
project rather than continuing.

### 6. Run the staging security test

Run `supabase/tests/staging_security_test.sql` only after A/A/B checks pass.
It seeds synthetic Auth users, uses authenticated roles/JWT claims, asserts
positive and negative cases, and ends with `ROLLBACK`. Its bootstrap checks
duplicate the bootstrap logic; they do not execute the actual bootstrap file.

**Expected:** every assertion completes and the script reaches its final
`ROLLBACK`. The staging Admin remains active; synthetic rows and test audit
records are absent after reconnecting.

**STOP:** any assertion/error or unclear transaction state. Roll back the
failed transaction on that connection if it remains open. Reconnect and check
that no test changes persisted before retrying. Never continue on an uncertain
database state.

## Private migration execution and verification record

Keep this record private with staging evidence. Do not include credentials,
connection strings, real emails, or unrelated personal data. Record the project
reference privately; use a redacted alias in any shared report. Create one
execution record per migration. Never fill in evidence that is unavailable.

| Field | Evidence to record |
| --- | --- |
| Project identity | Dashboard project name and project reference; timestamped private Dashboard evidence; confirm it matches the configured target |
| Independent identity checks | Two authorized operators' names/initials, independent project-name/reference checks, and UTC timestamps before submission |
| Pre-execution state | Timestamped read-only catalog inventory showing application tables and migration registry state before the migration; for Migration 1, confirm no RecruitFlow application tables or migration records |
| Migration submission | Exact filename and exact original SQL text submitted; retain that exact copy privately and record its SHA-256 hash |
| Execution event | UTC submission/completion time, executing operator, Dashboard project identity at execution, and exact success output or exact error output |
| Post-execution verification | Timestamped read-only catalog output and per-category comparison against the exact submitted copy; list tables/columns, constraints, RLS, policies, functions, triggers, indexes, grants, and unexpected objects as applicable |
| Independent review | Reviewer name/initials, UTC time, evidence reviewed, exact-match result or precise differences; mismatch or uncertainty means STOP |
| Registry status | `No migration registry available; no registry records created, inserted or repaired.` Otherwise record the exact registry inspected and rows observed. Never create or repair a registry as part of this procedure. |
| Object key from manual gate | Exact object/group name; do not omit any member of a group |
| Expected definition | Repository file and relevant DDL/policy/function/trigger definition reviewed |
| Actual definition | Catalog output from the staging baseline run (`pg_get_constraintdef`, `pg_get_indexdef`, policy expressions, `pg_get_functiondef`/source, trigger definition, columns/defaults, ACLs) |
| Comparison result | Exact match, or precise mismatch; a mismatch means STOP |
| Reviewer and independent checker | Authorized operator names/initials and confirmation that both reviewed the same project reference |
| Project identity evidence | Private staging project name/reference confirmation; no production identifier |
| `operator_verified` decision | `true` only after every object in that row exactly matches; otherwise `false` |
| Review script copy | UTC timestamp and SHA-256/identifier of the temporary read-only baseline verifier copy, if used; keep it separate from the submitted migration copy |

Do not proceed if any required execution-record field is blank, ambiguous, or
mismatched. A later exact catalog match cannot replace missing evidence of the
original submitted SQL. A registry-free manual execution record is external
operator evidence, not Supabase migration history. No baseline approval is
implied by this package; only a staging run with recorded evidence and the
final `BASELINE PASS` can clear the baseline gate.
