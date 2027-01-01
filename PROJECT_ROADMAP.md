# RecruitFlow Project Roadmap

Last reviewed: 2026-12-26

## Verified locally

- React/Vite application routes and candidate, recruiter, and admin pages are present.
- Candidate signup does not request a privileged role. Recruiter access is requested and reviewed through proposed database operations.
- Application status helpers, role helpers, and their current unit tests are present.
- `npm.cmd run test`, `npm.cmd run lint`, and `npm.cmd run build` pass locally.
- Netlify build and publish settings are present in repository configuration.

## In progress

- The admin UI calls the server-authorized recruiter review, account status, candidate inspection, and audit operations defined in the Phase 2 SQL proposal.
- Stabilization and documentation are being completed against current code and locally available evidence.

## Blocked on staging evidence

- Complete the private Migration 1 execution/provenance record and independent review for `RecruitFlow-staging-clean` (`yuzvfkgwbrtklfdbyvlw`); then separately reconcile the full two-migration baseline.
- Execute and validate application withdrawal, membership administration, bootstrap, and security test SQL in staging.
- Verify auth confirmation and recovery redirects with staging accounts for candidate, recruiter, and admin roles.
- Run real data privacy and ownership checks with separate accounts.

## Awaiting authorized production work

- Any production SQL change requires a reviewed exact SQL package, backup/recovery procedure, staging results, and explicit approval.
- Production Netlify deployment requires a release summary and explicit approval.
- Production Supabase Auth URL settings must not be changed without explicit approval.

## Recommended next sequence

1. Capture a redacted live schema/catalog snapshot and migration history without changing production.
2. Reconcile migration provenance and the snapshot with the baseline migrations; do not proceed to Migration 2 until the documented Migration 1 provenance gate passes.
3. Fix any staging failures, then run browser flows with separate staging accounts.
4. Re-run the complete local suite and dependency audit with registry access.
5. Prepare a reviewed release commit and reconcile it with the current GitHub remote.
6. Obtain approval for production database changes and, separately, the deployment.
