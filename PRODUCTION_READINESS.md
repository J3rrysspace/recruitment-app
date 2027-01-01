# RecruitFlow production readiness

Updated: 2026-12-27

## Decision

**NOT PRODUCTION READY.** Local tests/build and both dependency audits pass
after a semver-compatible lockfile update. A local Netlify routing fix now
preserves crawler files and supports direct navigation to every registered
React route. That fix has not been deployed. Migration 1 original provenance
remains unverified, Migration 2 is unauthorized, and no combined baseline pass
exists. Production database identity and hosted deployment configuration remain
unverified.

Frontend readiness is separate from full-platform readiness. A successful Vite
build does not verify authentication, RLS, RPCs, deployment configuration, or
real user workflows.

## Status

| Area | Classification | Evidence and limit |
| --- | --- | --- |
| Local application build | COMPLETE AND VERIFIED | `npm.cmd run build` succeeded after local changes. |
| Local unit tests | COMPLETE AND VERIFIED | `npm.cmd test` passed after local changes; see `TESTING_REPORT.md` for the current count. |
| Lint | COMPLETE AND VERIFIED | `npm.cmd run lint` exited successfully after local changes. |
| Authentication and role flows | IMPLEMENTED BUT NOT FULLY VERIFIED | Source and unit helpers inspected; no real staged accounts or browser E2E run. |
| Database baseline | BLOCKED | Catalog shows Migration 1 schema and no Migration 2 objects. `list_migrations` returned empty; Auth's own migration table is unrelated. Migration 1 evidence/review are unavailable here; no combined `BASELINE PASS`. |
| Production database target | BLOCKED | `src/.env.local` points to project reference `dzezjibvludyhwpymfkd`, distinct from both staging refs. Its production role and Dashboard identity could not be verified; treat it as an unverified candidate, not confirmed production. |
| Phase 2 security behavior | BLOCKED | Proposals and staging security test are unexecuted and not integration-tested. |
| Dependency vulnerability audit | COMPLETE AND VERIFIED | Both production-only and full npm audits report zero vulnerabilities after in-range fixes; no `--force` upgrade was used. |
| SEO configuration | COMPLETE AND VERIFIED (LOCAL) | Built crawler files have correct content, valid XML, canonical host, and no localhost/staging URLs; the public live responses remain unfixed until deployment. |
| Netlify routing fix | COMPLETE AND VERIFIED (LOCAL) | Removed global SPA catch-all; explicit rewrites cover all React routes. Local preview verified crawler contents/types and route navigation. |
| Netlify deployment | BLOCKED | Public site is reachable but still has the prior deployment. Browser/Netlify integration, deployed commit, branch, environment settings, Auth redirects, and interactive smoke tests remain unverified. |
| Backup and recovery | BLOCKED | No restore evidence for the production database was available. |
| Git synchronization | PARTIALLY RESOLVED | `git fetch origin` succeeded. Current topic branch matches its remote; `origin/main` is one merge commit ahead. No merge, commit, or push was made. GCM account listing fails because its Windows credential store cannot persist credentials. |

## Release gates

1. Complete and independently review the private Migration 1 provenance record
   for the clean staging project.
2. Obtain authorization for Migration 2, execute it only under the approved
   staging workflow, and obtain the combined baseline `BASELINE PASS`.
3. Review and separately authorize Phase 2 proposals; run staging security and
   real account workflow checks.
4. Verify production backup/restore, environment separation, Auth redirect
   settings, and the deployed commit.
5. Dependency audits are verified at zero vulnerabilities. After Netlify access
   is restored and the routing fix is deployed, complete browser smoke tests
   against the live site and inspect console/network errors.
6. Prepare a release summary and receive explicit deployment authorization.

## Investigation update

Read-only staging inspection returned three public application tables with RLS
enabled, ten policies, four current triggers, five private functions, and
Migration 1 status/default definitions. The Migration 2 status normalizer,
trigger, and withdrawal policy are absent. No public/private migration registry
was found; the Supabase Auth-owned `auth.schema_migrations` table is not
RecruitFlow history. The MCP catalog confirms current object shape only; it
cannot supply the missing original submitted SQL, timestamp, operator checks,
or approval. No SQL was modified or executed in this investigation.

GitHub DNS resolves and reviewed HTTPS access works. The fetched remote has
`main` at `eeaba11` and `reconcile-github-history` at `e3faeca`; the current
topic branch matches its upstream. GCM 2.9.1 is installed, but its account-list
command reports `Unable to persist credentials with the 'wincredman' credential
store`. The public repository can be read without authentication; the
authorized GitHub account itself was not verified.

The public Netlify host previously returned HTTP 200 for app routes, `/robots.txt`,
and `/sitemap.xml`; both crawler paths returned the SPA HTML shell. The root
cause in the repository was the global `/* /index.html 200` rewrite. Netlify's
request chain evaluates redirects before static-file lookup, so the catch-all
matched those requests. `public/_redirects` now contains only explicit React
routes and no global catch-all. Vite copied both crawler files and the rules
into `dist`; local preview returned exact contents with `text/plain` and
`text/xml`, and all 11 registered React paths returned HTTP 200. The fix has
not been deployed. Netlify plugin is catalogued but not installed; settings,
deploy branch/logs and live browser behavior remain unverified.

The local candidate Supabase ref is `dzezjibvludyhwpymfkd`. Using its local
publishable key in memory, Auth health returned HTTP 200, but PostgREST OpenAPI
and a zero-row `profiles` GET returned HTTP 401. No Supabase CLI, management
token, or production MCP connection is available. Candidate name, status,
purpose, schema, RLS, and migration history cannot be confirmed. No key value
was printed. No production database change, proposal execution, or deployment
was performed.

No production database change, proposal execution, or deployment was performed
as part of this work.
