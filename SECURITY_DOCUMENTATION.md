# Security Documentation

## Browser credentials

The frontend reads `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. A publishable key is expected to be browser-visible. Never place a service-role key, database password, or other privileged secret in a `VITE_` variable or committed file. `.gitignore` excludes local environment files; `src/.env.example` contains placeholders only.

## Authorization

Route guards improve navigation but are not a security boundary. Supabase grants, RLS, constraints, triggers, and narrowly scoped RPCs must enforce all access. The Phase 2 proposal uses explicit role memberships, checks active account status, prevents public admin assignment, and records administrative operations. The proposal is not proven installed in a live project.

## Privacy and integrity goals

- Candidates see their own application data.
- Recruiters see applications for their own jobs.
- Public job listing access does not expose applicant records.
- Application ownership and status changes are validated by database rules.
- Job closure preserves historical applications.
- Admin candidate inspection and changes use audited RPCs in the proposal.
- Recruiter approval does not create an Admin membership.

## Operational controls

Before any database change, compare the exact live catalog, confirm a recoverable backup, test in isolated staging, review the exact SQL and recovery steps, and obtain explicit approval. Never bootstrap an administrator by choosing an arbitrary user. The initial-admin script requires a verified UUID and owner-controlled execution.

## Verification limits

The clean staging database was inspected read-only for Migration 1 object definitions. Migration 2, Phase 2 proposals, and the staging security SQL test have not been executed. The old and new staging projects are distinct; Migration 1 provenance evidence for the new project and the combined baseline gate remain pending. No production database was changed. Static source review and the local unit suite do not prove RLS or RPC behavior. No service-role key was found in the environment-variable references scanned in source and documentation; environment values were not printed.

## Static application findings

- **Fixed:** the login form previously ignored profile and role-membership query errors and accepted the router's requested path without checking that it was an internal path. It now surfaces non-missing membership errors, requires a profile/known membership for default routing, and rejects external or malformed return paths. The only legacy fallback is for an explicitly missing membership table.
- **Fixed:** password recovery handlers previously used `event.currentTarget` after an awaited network request. They now retain the form element before awaiting.
- **Fixed:** an application error boundary now provides a reload fallback; sign-out failures are shown inline instead of through a blocking alert; admin account status changes require confirmation.
- **Potential/unverified:** client-side checks are navigation and UX only. RLS, SQL function ownership/ACLs, trigger behavior, role synchronization, and admin audit semantics remain unverified until the authorized staging migrations and security tests pass.
- **No confirmed critical/high issue from this static pass:** this is not a security certification. SQL proposal review cannot replace database execution in disposable staging with separate test accounts.
