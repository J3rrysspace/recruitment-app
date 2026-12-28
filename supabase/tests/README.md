# RecruitFlow staged security tests

`staging_security_test.sql` is a destructive-in-transaction test for a disposable
Supabase staging project only. It inserts synthetic rows into `auth.users`, so
never run it against production or a shared environment with colliding UUIDs.
The script rolls back its inserts and mutations at the end.

Required order:

1. Reconcile staging schema, grants, constraints, RLS policies, functions,
   triggers, and migration history against the approved baseline.
2. Apply `202612210001_application_withdrawal.sql` in staging.
3. Apply `202612210002_multi_role_admin.sql` in staging.
4. Replace `<VERIFIED_AUTH_USER_UUID>` in
   `202612210003_initial_admin_bootstrap.sql` with the verified staging owner
   account UUID, then run the bootstrap script once (reruns for the same user
   are idempotent; a different existing Admin blocks provisioning).
5. Run `staging_security_test.sql` in a disposable staging transaction.
6. Inspect all audit rows and confirm the rollback leaves no synthetic records.

The test creates synthetic Auth users, lets the signup trigger create candidate
profiles, seeds recruiter/Admin memberships as the database owner, sets actual
`request.jwt.claims`, and switches to the `authenticated` database role for
positive and negative RLS/RPC assertions. It tests withdrawal, role isolation,
recruiter and Admin status transitions, confirmed-email approval, suspension,
and audit actor/status fields.

Frontend RPC contract reviewed against SQL:

| Frontend call | SQL signature | SQL result |
| --- | --- | --- |
| `withdraw_application` with `{ p_application_id: uuid }` | `public.withdraw_application(p_application_id uuid)` | `void` |
| `request_recruiter_access` with no args | `public.request_recruiter_access()` | `uuid` |
| Admin status update with `{ p_application_id, p_status, p_reason_code }` | `public.admin_set_application_status(p_application_id uuid, p_status text, p_reason_code text)` | `void` |

Admin-only projections and operations are defined as scoped SQL RPCs, but the
current frontend does not call them. No service-role key belongs in the browser.
