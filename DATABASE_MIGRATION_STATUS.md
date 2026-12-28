# RecruitFlow database migration status

Updated: 2026-12-26

## Project identity and status

| Project | Reference | Status |
| --- | --- | --- |
| Old `RecruitFlow-staging` | `bnwqsltaosggcitnbhrr` | **BLOCKED.** Its Migration 1 provenance is unresolved. Do not use this project's catalog as evidence for the new project. |
| New `RecruitFlow-staging-clean` | `yuzvfkgwbrtklfdbyvlw` | Migration 1 was reported successful and its resulting objects were compared with the Migration 1 file. The original execution record and independent review remain pending. Migration 2 is not authorized. No combined `BASELINE PASS` exists. |

The connected `supabase-staging` MCP read-only inspection currently shows the
three Migration 1 public tables (`profiles`, `jobs`, and `applications`), their
Migration 1 columns/checks, ten Migration 1 policies, four Migration 1
triggers, five private helper functions, and the four declared application
indexes plus primary/unique indexes. The exact current definitions and ACL
results are in the read-only catalog output from this investigation. The
application status is still `submitted` with the Migration 1 status check; the
Migration 2 normalizer function/trigger and withdrawal policy are absent. This
matches the reported sequence that Migration 2 has not run. It is not a
Migration 1 provenance record.

Supabase `list_migrations` returned an empty list. No application migration
registry table was found in `public` or `private`. `auth.schema_migrations`
exists as a Supabase Auth-owned system table and is not RecruitFlow migration
history. The old project's prior inspection is not evidence for this project.
The connection is the `supabase-staging` MCP configured for the clean staging
reference in the prior configuration check; this session had no browser access
to independently confirm the reference in Dashboard.

The original Migration 1 evidence remains unavailable in the workspace and was
not supplied as an accessible private record: the two operator checks, original
preflight artifact, exact submitted SQL copy/hash, original timestamp/output,
and signed independent review cannot be verified here. The current repository
file and current catalog comparison cannot replace those artifacts. Do not
reconstruct missing evidence.

## Migration state

| Item | State |
| --- | --- |
| `202610120001_recruitflow.sql` | Current catalog is structurally consistent with Migration 1; original execution evidence and independent review remain unavailable/unverified. |
| Supabase migration registry | `list_migrations` returned `[]`; no public/private application registry found. Do not create, insert, or repair records. Supabase Auth's `auth.schema_migrations` is unrelated. |
| `202611290002_completion.sql` | Current Migration 2 objects/status changes are absent; not executed and not authorized. |
| Read-only baseline verifier | No `BASELINE PASS` has been obtained. It checks the combined two-migration schema and does not establish execution provenance. |
| Phase 2 proposals and bootstrap | Not authorized. |

## Required Migration 1 operator evidence

Keep evidence private. Record the items below only from actual available
artifacts and operator attestations:

- Dashboard name and project reference, plus private identity evidence.
- Two authorized operators' independent identity checks, initials, and UTC
  timestamps before the SQL submission.
- Timestamped initial read-only inventory showing no RecruitFlow tables and no
  migration records.
- Exact migration filename, exact original submitted SQL copy, and SHA-256 of
  that copy. Verify the retained copy matches the repository migration file.
- Executing operator, UTC submission/completion time, and exact Dashboard
  output or error.
- Timestamped read-only post-execution catalog output, with each category
  compared against the exact submitted file.
- Independent reviewer, UTC review time, and exact-match result or precise
  differences.
- Explicit registry statement: `No migration registry available; no registry
  records created, inserted or repaired.`

If an original submitted copy or credible preflight/execution evidence is not
available, record it as unavailable. Do not label the provenance resolved. A
private record is an external audit trail, never Supabase migration history.
This investigation found no accessible private Migration 1 record; no artifact
was reconstructed or inferred from the current SQL file.

## Evidence recovery result

Read-only searches covered the current workspace, the dated local backup
`C:\Users\HP\Projects\recruitment-app-backup-20261220-verified`, Codex
attachment filenames, reachable Git history, reflogs, and dangling Git objects.
The backup contains the two migration SQL files and an older README, but no
execution record or Dashboard artifact. Dangling Git objects contain prior
staging instructions/verifier SQL and migration source, not original execution
evidence. No screenshots, exports, or audit records were found.

Still missing/unverified: (1) timestamped target-project identity artifact;
(2) two contemporaneous independent operator checks; (3) timestamped original
pre-execution inventory; (4) exact original submitted SQL copy and its original
SHA-256; (5) original UTC execution timestamp; (6) exact retained SQL Editor
success output; (7) retained post-execution catalog output tied to that exact
copy; (8) per-category comparison record; and (9) independent reviewer
identity, timestamp, and approval. The user-reported success and current live
catalog are not substitutes. Migration 2 remains STOP.

## Migration 2 gate

Migration 2 may proceed only when all of the following are documented and
independently reviewed:

1. Both authorized operators confirm `RecruitFlow-staging-clean` and reference
   `yuzvfkgwbrtklfdbyvlw` immediately before the action.
2. Migration 1's pre-execution clean inventory, exact submitted copy/hash,
   Dashboard success output, post-execution catalog comparison, and independent
   review are complete and consistent.
3. The registry is documented as absent/empty without any fabricated or repaired
   rows; there is no conflicting history or unexplained object.
4. The exact Migration 1 schema comparison has no unresolved difference.

If any condition is missing, contradictory, or reconstructed, STOP. Do not
replay Migration 1. A full `BASELINE PASS` is not a precondition to Migration 2:
the documented sequence runs Migration 2 next, then runs the combined read-only
baseline verifier and exact-definition review. `BASELINE PASS` is required
before Phase 2 proposals.

See [STAGING_EXECUTION_PACKAGE.md](supabase/STAGING_EXECUTION_PACKAGE.md),
[STAGING_RUNBOOK.md](supabase/STAGING_RUNBOOK.md), and
[PROJECT_COMPLETION_TRACKER.md](PROJECT_COMPLETION_TRACKER.md).
