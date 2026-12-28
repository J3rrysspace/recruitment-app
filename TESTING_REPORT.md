# Testing Report

Updated: 2026-12-27

| Test | Expected | Actual | Result |
| --- | --- | --- | --- |
| `npm.cmd test` | Unit tests pass | 4 test files, 15 tests passed | COMPLETE AND VERIFIED |
| `npm.cmd run lint` | No ESLint errors | Exit 0 | COMPLETE AND VERIFIED |
| `npm.cmd run build` | Production bundle builds and copies public files | Vite 8.4.6 built successfully; `dist/robots.txt`, `dist/sitemap.xml`, and `dist/_redirects` are present | COMPLETE AND VERIFIED |
| `npm.cmd ls --depth=0` | Installed direct dependencies match the package manifest | Exit 0; all listed direct dependencies are installed | COMPLETE AND VERIFIED |
| Local preview route checks | SPA routes preserve direct navigation | `/`, `/careers`, `/jobs`, `/jobs/example`, `/login`, `/signup`, `/forgot-password`, `/reset-password`, `/candidate`, `/recruiter`, and `/admin` returned HTTP 200 | COMPLETE AND VERIFIED |
| Local crawler-file checks | Static files return actual content and suitable types | `/robots.txt`: HTTP 200 `text/plain`, exact match to `dist/robots.txt`; `/sitemap.xml`: HTTP 200 `text/xml`, exact match to `dist/sitemap.xml` | COMPLETE AND VERIFIED |
| `npm.cmd audit --omit=dev` and `npm.cmd audit` | No unresolved known dependency vulnerabilities | Both passed after in-range `npm audit fix`; zero vulnerabilities | COMPLETE AND VERIFIED |
| Supabase staging baseline/security SQL | All gates pass | Migration 1 was inspected read-only; the combined baseline script and security test were not run. Migration 1 provenance record/review remain pending; Migration 2 is unauthorized. | BLOCKED |
| Candidate/recruiter/admin browser flows | Expected operations work with separate accounts | Not run; no browser automation harness or approved staged account workflow available | BLOCKED |
| Public deployed route checks | Public paths return expected content | Previous live check: crawler paths returned SPA HTML. Local routing fix is not deployed; no live response change is claimed. Browser interaction not performed. | BLOCKED ON DEPLOYMENT |
| GitHub remote verification | Current remote state can be confirmed | `git fetch origin` succeeded; current branch matches remote topic, remote `main` is one merge commit ahead. No commit or push made. | COMPLETE (REMOTE READ) |

The 15 automated tests cover role normalization, legacy role compatibility,
role capabilities, application status normalization, recruiter transition
rules, and safe post-login routing. Database ownership, duplicate prevention,
withdrawal, RLS isolation, and administrative RPC behavior have not been
integration-tested. Local preview checks verify local HTTP delivery. Public
HTTP checks confirm the deployed host responds but do not verify rendered pages
or interactive Supabase workflows. The current `_redirects` file rewrites only
registered React routes; no catch-all rule can match crawler files. The local
preview serves both crawler files directly. The connected audit first
identified nine vulnerable dependency groups, including critical Vite and
cross-spawn findings; in-range fixes were applied without `--force`, and both
audits now report zero.
