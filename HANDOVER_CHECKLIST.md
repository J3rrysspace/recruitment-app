# RecruitFlow Handover Checklist

## Product

- [x] Candidate, recruiter, and administrator routes/pages are present in source.
- [x] Candidate signup removes client-selected privileged role assignment.
- [x] Recruiter access request and admin review UI are present.
- [x] Local unit tests, lint, and production build pass.
- [ ] Candidate, recruiter, and administrator workflows verified against staging Supabase.
- [ ] Email confirmation, password recovery, application submission, and withdrawal verified end to end.

## Database and security

- [x] Baseline migrations and staged proposals are documented.
- [x] No production database mutation was made during this task.
- [ ] Live schema and migration provenance reconciled.
- [ ] Proposal SQL passed disposable staging execution and security tests.
- [ ] Production backup and recovery evidence reviewed.
- [ ] Production SQL separately approved and applied, if required.

## Hosting and source control

- [x] Repository Netlify build/publish and SPA fallback configuration reviewed.
- [ ] Current GitHub remote verified and approved changes pushed.
- [ ] Deployed Netlify commit and environment verified.
- [ ] Production deployment separately approved and smoke-tested.

## Client operations

- [x] Setup, user, admin, security, maintenance, database, and deployment documents prepared.
- [ ] Client-specific operator identities and access channels supplied by the client.
- [ ] Backup ownership, schedule, and restore rehearsal agreed and verified.
- [ ] Known limitations accepted after staging and production verification.

No client credentials, contractual promises, or service-level commitments are included. Items marked incomplete remain open until evidence is recorded.
