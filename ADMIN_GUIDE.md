# Administrator Guide

## Access

Admin access is not available through public signup. The proposed initial-admin bootstrap is a separately reviewed, owner-run SQL operation against a verified account UUID after the multi-role schema has passed staging checks. It must never be run against an unverified project.

## Admin workspace

The `/admin` page reads recruiter requests and recent audit records. It can review pending access requests, inspect a candidate through audited RPCs, review recent application status records, and suspend/reactivate an account through an admin RPC. Admins retain candidate and recruiter capabilities in the proposed membership model.

## Database dependency

These UI controls depend on `supabase/proposals/202612210002_multi_role_admin.sql`. Its server-side checks and RLS are the authorization boundary. The proposal has not been verified or applied to a hosted database. If a required function or policy is missing, the page reports an error; do not bypass it with a service-role key.

## Operational care

Use review notes and reason codes as required by the database operation. Verify target accounts before suspension or recruiter review. Preserve the append-only audit log. The database prevents suspension of the last active Admin in the proposal, but this behavior still needs staging validation.
