-- Synthetic security regression checks for a disposable Supabase staging database.
-- Requires the reconciled core schema plus both Phase 2 proposals.
-- This transaction rolls back all synthetic Auth users, profiles, jobs and apps.

begin;

-- Reset both Supabase claim formats before the seed triggers execute. Local
-- settings are transaction-scoped and will be rolled back at the end.
select set_config('request.jwt.claim.sub', '', true);
select set_config('request.jwt.claims', '{}', true);
do $assert_no_seed_identity$
begin
  if auth.uid() is not null then
    raise exception 'JWT identity must be null before synthetic seeding.';
  end if;
end;
$assert_no_seed_identity$;

create temporary table phase2_test_ids (
  candidate_id uuid primary key,
  other_candidate_id uuid not null,
  recruiter_id uuid not null,
  other_recruiter_id uuid not null,
  admin_id uuid not null,
  unconfirmed_candidate_id uuid not null,
  job_id uuid,
  other_job_id uuid,
  app_id uuid,
  other_app_id uuid,
  recruiter_app_id uuid,
  unconfirmed_request_id uuid
) on commit drop;
insert into phase2_test_ids values (
  '00000000-0000-4000-8000-000000000101',
  '00000000-0000-4000-8000-000000000102',
  '00000000-0000-4000-8000-000000000103',
  '00000000-0000-4000-8000-000000000104',
  '00000000-0000-4000-8000-000000000105',
  '00000000-0000-4000-8000-000000000106',
  null, null, null, null, null, null
);
grant select on phase2_test_ids to authenticated;

do $seed_auth$
declare
  r record;
begin
  for r in select * from phase2_test_ids loop
    if exists (select 1 from auth.users where id in (
      r.candidate_id, r.other_candidate_id, r.recruiter_id,
      r.other_recruiter_id, r.admin_id, r.unconfirmed_candidate_id
    )) then
      raise exception 'Synthetic Auth UUID collision; choose fresh staging-only UUIDs.';
    end if;
  end loop;
end;
$seed_auth$;

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password,
  email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
  created_at, updated_at
)
select
  '00000000-0000-0000-0000-000000000000'::uuid,
  x.user_id,
  'authenticated', 'authenticated', x.email, '', x.confirmed_at,
  '{"provider":"email","providers":["email"]}'::jsonb,
  jsonb_build_object('full_name', x.name, 'requested_role', x.requested_role),
  now(), now()
from phase2_test_ids ids
cross join lateral (values
  (ids.candidate_id, 'p2-candidate@example.invalid', 'P2 Candidate', null, now()),
  (ids.other_candidate_id, 'p2-other-candidate@example.invalid', 'P2 Other Candidate', null, now()),
  (ids.recruiter_id, 'p2-recruiter@example.invalid', 'P2 Recruiter', null, now()),
  (ids.other_recruiter_id, 'p2-other-recruiter@example.invalid', 'P2 Other Recruiter', null, now()),
  (ids.admin_id, 'p2-admin@example.invalid', 'P2 Admin', null, now()),
  (ids.unconfirmed_candidate_id, 'p2-unconfirmed@example.invalid', 'P2 Unconfirmed', 'recruiter', null)
) as x(user_id, email, name, requested_role, confirmed_at);

-- Exercise the owner-only bootstrap's same-UUID rerun and second-UUID guard
-- against the already-verified staging Admin. Keep this transaction rolled back.
select set_config('recruitflow.actor_type', 'owner_bootstrap', true);
select pg_advisory_xact_lock(161803398, 271828182);
do $bootstrap_same_uuid$
declare v_admin uuid; v_count bigint;
begin
  select count(*) into v_count from public.user_roles where role='admin';
  if v_count<>1 then raise exception 'Bootstrap regression requires exactly one already-bootstrapped staging Admin.'; end if;
  select user_id into v_admin from public.user_roles where role='admin';
  if not exists(select 1 from public.profiles p join auth.users au on au.id=p.id
    where p.id=v_admin and p.account_status='active' and au.email_confirmed_at is not null) then
    raise exception 'Verified staging Admin must remain active with confirmed email.';
  end if;
  -- Same core decisions as 202612210003_initial_admin_bootstrap.sql.
  if exists (select 1 from public.user_roles where role='admin' and user_id<>v_admin) then
    raise exception 'Unexpected pre-existing synthetic Admin during bootstrap test.';
  end if;
  if not exists (select 1 from public.profiles p join auth.users au on au.id=p.id
    where p.id=v_admin and p.account_status='active' and au.email_confirmed_at is not null) then
    raise exception 'Synthetic bootstrap target must be active and email-confirmed.';
  end if;
  insert into public.user_roles(user_id,role,created_by)
  values (v_admin,'candidate',null),(v_admin,'recruiter',null),(v_admin,'admin',null)
  on conflict(user_id,role) do nothing;
  if (select count(*) from public.user_roles where user_id=v_admin and role in ('candidate','recruiter','admin'))<>3 then
    raise exception 'Verified staging Admin does not have Candidate, Recruiter, and Admin memberships.';
  end if;
end;
$bootstrap_same_uuid$;

do $bootstrap_rerun_and_second_uuid$
declare
  v_admin uuid;
  v_other uuid := (select other_candidate_id from phase2_test_ids);
  v_memberships_before bigint;
  v_audits_before bigint;
  v_admin_audits_before bigint;
begin
  select user_id into v_admin from public.user_roles where role='admin';
  select count(*) into v_memberships_before from public.user_roles where user_id in (v_admin,v_other);
  select count(*) into v_audits_before from public.admin_audit_log where target_user_id in (v_admin,v_other);
  select count(*) into v_admin_audits_before from public.admin_audit_log where target_user_id=v_admin;

  -- Re-run same-UUID bootstrap body: ON CONFLICT is idempotent and bootstrap
  -- audit is emitted only if this target did not already have Admin membership.
  if exists(select 1 from public.user_roles where role='admin' and user_id<>v_admin) then
    raise exception 'Same-UUID bootstrap unexpectedly saw a different Admin.';
  end if;
  insert into public.user_roles(user_id,role,created_by)
  values(v_admin,'candidate',null),(v_admin,'recruiter',null),(v_admin,'admin',null)
  on conflict(user_id,role) do nothing;
  if not exists(select 1 from public.user_roles where user_id=v_admin and role='admin') then
    raise exception 'Same-UUID bootstrap rerun lost Admin membership.';
  end if;
  if (select count(*) from public.admin_audit_log where target_user_id=v_admin)<>v_admin_audits_before then
    raise exception 'Same-UUID bootstrap rerun unexpectedly changed audit records.';
  end if;

  -- The production script's first guard must reject another UUID before any
  -- insert. Confirm both membership and audit state are unchanged.
  begin
    if exists(select 1 from public.user_roles where role='admin' and user_id<>v_other) then
      raise exception 'A different Admin is already provisioned; refusing duplicate bootstrap.';
    end if;
    insert into public.user_roles(user_id,role,created_by)
    values(v_other,'candidate',null),(v_other,'recruiter',null),(v_other,'admin',null)
    on conflict(user_id,role) do nothing;
    raise exception 'Bootstrap with a different UUID was incorrectly allowed.';
  exception when others then
    if sqlerrm <> 'A different Admin is already provisioned; refusing duplicate bootstrap.' then raise; end if;
  end;
  if (select count(*) from public.user_roles where user_id in(v_admin,v_other))<>v_memberships_before then
    raise exception 'Rejected second bootstrap changed memberships.';
  end if;
  if (select count(*) from public.admin_audit_log where target_user_id in(v_admin,v_other))<>v_audits_before then
    raise exception 'Rejected second bootstrap changed audit records.';
  end if;
  if exists(select 1 from public.user_roles where user_id=v_other and role='admin') then
    raise exception 'Rejected second bootstrap provisioned the other Admin.';
  end if;
end;
$bootstrap_rerun_and_second_uuid$;

-- Auth signup trigger supplies Candidate memberships. Seed privileged staging
-- memberships as the database owner, including Admin capability rows.
insert into public.user_roles (user_id, role)
select recruiter_id, 'recruiter' from phase2_test_ids
union all select other_recruiter_id, 'recruiter' from phase2_test_ids;

-- Keep the synthetic Admin as the only active Admin for the final-Admin
-- suspension assertion. This is rolled back with all other test changes.
update public.profiles p
set account_status = 'suspended'
where p.id in (
  select ur.user_id from public.user_roles ur where ur.role = 'admin'
)
and p.id <> (select admin_id from phase2_test_ids);

with created_job as (
insert into public.jobs (
  recruiter_id, title, department, location, employment_type, status, description
)
select recruiter_id, 'P2 own synthetic role', 'Testing', 'Remote', 'Full-time', 'open', 'Synthetic only'
from phase2_test_ids
returning id
)
update phase2_test_ids set job_id = (select id from created_job);

with created_job as (
insert into public.jobs (
  recruiter_id, title, department, location, employment_type, status, description
)
select other_recruiter_id, 'P2 other synthetic role', 'Testing', 'Remote', 'Full-time', 'open', 'Synthetic only'
from phase2_test_ids
returning id
)
update phase2_test_ids set other_job_id = (select id from created_job);

with created_app as (
insert into public.applications (job_id, candidate_id, cover_letter)
select job_id, candidate_id, 'Synthetic test note' from phase2_test_ids
returning id
)
update phase2_test_ids set app_id = (select id from created_app);

with created_app as (
insert into public.applications (job_id, candidate_id, cover_letter)
select other_job_id, other_candidate_id, 'Synthetic other note' from phase2_test_ids
returning id
)
update phase2_test_ids set other_app_id = (select id from created_app);

with created_app as (
insert into public.applications (job_id, candidate_id, cover_letter)
select job_id, other_candidate_id, 'Synthetic recruiter note' from phase2_test_ids
returning id
)
update phase2_test_ids set recruiter_app_id = (select id from created_app);

update public.profiles
set account_status = 'suspended'
where id = (select other_candidate_id from phase2_test_ids);

-- Pending recruiter request from a user without confirmed email.
select set_config('request.jwt.claim.sub',
  (select unconfirmed_candidate_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select unconfirmed_candidate_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
select public.request_recruiter_access();
do $pending_recruiter_denied$
declare v_ids phase2_test_ids%rowtype;
begin
  select * into v_ids from phase2_test_ids;
  begin
    insert into public.jobs (
      recruiter_id, title, department, location, employment_type, status
    ) values (
      v_ids.unconfirmed_candidate_id, 'P2 unauthorized job', 'Testing',
      'Remote', 'Full-time', 'open'
    );
    raise exception 'Pending recruiter request unexpectedly granted job access.';
  exception when sqlstate '42501' then null;
  end;
end;
$pending_recruiter_denied$;
reset role;
update phase2_test_ids set unconfirmed_request_id = (
  select id from public.recruiter_requests where user_id = unconfirmed_candidate_id and status = 'pending'
);

-- Candidate visibility, candidate-only withdrawal, status and identity safety.
select set_config('request.jwt.claim.sub',
  (select candidate_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select candidate_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
do $candidate_checks$
declare
  v_ids phase2_test_ids%rowtype;
  v_count integer;
  v_status text;
begin
  select * into v_ids from phase2_test_ids;
  select count(*) into v_count from public.applications;
  if v_count <> 1 then raise exception 'Candidate should read only their own application.'; end if;

  if has_table_privilege(current_user, 'public.applications', 'DELETE') then
    raise exception 'Authenticated role still has application DELETE privilege.';
  end if;
  if exists (select 1 from public.applications where id = v_ids.other_app_id) then
    raise exception 'Candidate read another candidate application.';
  end if;

  perform public.withdraw_application(v_ids.app_id);
  select status into v_status from public.applications where id = v_ids.app_id;
  if v_status <> 'withdrawn' then raise exception 'Eligible candidate withdrawal did not succeed.'; end if;

  begin
    insert into public.applications (job_id, candidate_id, cover_letter)
    values (v_ids.job_id, v_ids.candidate_id, 'Synthetic duplicate');
    raise exception 'Duplicate candidate application unexpectedly succeeded.';
  exception when sqlstate '23505' then null;
  end;

  begin
    perform public.withdraw_application(v_ids.app_id);
    raise exception 'Repeated withdrawal should have failed.';
  exception when sqlstate 'P0002' then null;
  end;

  begin
    update public.applications set status = 'hired' where id = v_ids.app_id;
    get diagnostics v_count = row_count;
    if v_count > 0 then raise exception 'Candidate changed application status directly.'; end if;
  end;
end;
$candidate_checks$;
reset role;

-- Recruiter is scoped to own jobs and applications; invalid status transitions fail.
select set_config('request.jwt.claim.sub',
  (select recruiter_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select recruiter_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
do $recruiter_checks$
declare
  v_ids phase2_test_ids%rowtype;
  v_count integer;
begin
  select * into v_ids from phase2_test_ids;
  select count(*) into v_count from public.applications;
  if v_count <> 2 then raise exception 'Recruiter should read only applications for owned jobs.'; end if;
  if has_table_privilege(current_user, 'public.jobs', 'DELETE') then
    raise exception 'Authenticated role still has job DELETE privilege.';
  end if;

  update public.applications set status = 'shortlisted' where id = v_ids.other_app_id;
  get diagnostics v_count = row_count;
  if v_count <> 0 then raise exception 'Recruiter updated another recruiter application.'; end if;

  begin
    update public.applications set status = 'hired' where id = v_ids.recruiter_app_id;
    raise exception 'Invalid recruiter transition pending -> hired should fail.';
  exception when sqlstate '42501' then null;
  end;
  update public.applications set status = 'shortlisted' where id = v_ids.recruiter_app_id;
  begin
    update public.applications
    set candidate_id = v_ids.candidate_id
    where id = v_ids.recruiter_app_id;
    raise exception 'Recruiter changed immutable application identity.';
  exception when sqlstate '42501' then null;
  end;
end;
$recruiter_checks$;
reset role;

-- Unconfirmed candidate request cannot be approved; confirmation makes it eligible.
select set_config('request.jwt.claim.sub',
  (select admin_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select admin_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
do $admin_checks$
declare
  v_ids phase2_test_ids%rowtype;
  v_count integer;
  v_transition_audit boolean;
  v_message text;
begin
  select * into v_ids from phase2_test_ids;
  select count(*) into v_count
  from public.user_roles
  where user_id = v_ids.admin_id
    and role in ('candidate', 'recruiter', 'admin');
  if v_count <> 3 then
    raise exception 'Synthetic Admin must have Candidate, Recruiter, and Admin memberships.';
  end if;

  select count(*) into v_count from public.applications;
  if v_count <> 0 then raise exception 'Admin direct application table read must not expose global records.'; end if;
  update public.applications
  set status = 'rejected'
  where id = v_ids.recruiter_app_id;
  get diagnostics v_count = row_count;
  if v_count <> 0 then raise exception 'Admin changed application status outside the dedicated RPC.'; end if;
  select count(*) into v_count from public.profiles;
  if v_count <> 1 then raise exception 'Admin direct profile table read must not expose global candidate profiles.'; end if;

  begin
    perform public.review_recruiter_request(v_ids.unconfirmed_request_id, 'approved', 'test');
    raise exception 'Admin approved an unconfirmed email.';
  exception when sqlstate '42501' then null;
  end;

  perform public.admin_set_account_status(
    v_ids.other_candidate_id, 'active', null
  );
  if not exists (
    select 1 from public.admin_list_candidate_profile(v_ids.other_candidate_id)
    where account_status = 'active'
  ) then raise exception 'Authorized Admin account reactivation did not succeed.'; end if;
  if not exists (
    select 1 from public.admin_audit_log l
    where l.actor_user_id = v_ids.admin_id
      and l.target_user_id = v_ids.other_candidate_id
      and l.action = 'account_status_changed'
      and l.details ->> 'actor_type' = 'admin'
      and l.details ->> 'from' = 'suspended'
      and l.details ->> 'to' = 'active'
  ) then raise exception 'Admin account-status audit record is missing or incorrect.'; end if;

  begin
    perform public.admin_set_account_status(
      v_ids.admin_id, 'suspended', 'security_concern'
    );
    raise exception 'Admin suspended the last active Admin unexpectedly.';
  exception when sqlstate '42501' then
    get stacked diagnostics v_message = message_text;
    if v_message <> 'The last active admin cannot be suspended.' then
      raise exception 'Last-Admin denial returned an unexpected authorization error: %',
        v_message;
    end if;
  end;
  if not exists (
    select 1 from public.profiles
    where id = v_ids.admin_id and account_status = 'active'
  ) then raise exception 'Last active Admin was suspended.'; end if;

  begin
    perform public.admin_set_application_status(v_ids.recruiter_app_id, 'withdrawn', 'correction');
    raise exception 'Invalid Admin transition shortlisted -> withdrawn should fail.';
  exception when sqlstate '42501' then null;
  end;

  perform public.admin_set_application_status(v_ids.recruiter_app_id, 'hired', 'correction');
  select exists (
    select 1 from public.admin_audit_log l
    where l.entity_type = 'application'
      and l.entity_id = v_ids.recruiter_app_id
      and l.action = 'application_status_changed'
      and l.details ->> 'previous_status' = 'shortlisted'
      and l.details ->> 'new_status' = 'hired'
      and l.details ->> 'actor_type' = 'admin'
      and l.actor_user_id = v_ids.admin_id
  ) into v_transition_audit;
  if not v_transition_audit then raise exception 'Admin status audit record is missing or incomplete.'; end if;

  if not exists (
    select 1 from public.admin_audit_log l
    where l.entity_id = v_ids.app_id
      and l.action = 'application_status_changed'
      and l.details ->> 'previous_status' = 'pending'
      and l.details ->> 'new_status' = 'withdrawn'
      and l.details ->> 'actor_type' = 'candidate'
      and l.actor_user_id = v_ids.candidate_id
  ) then raise exception 'Candidate withdrawal audit record is missing or incomplete.'; end if;

  if not exists (
    select 1 from public.admin_list_candidate_profile(v_ids.other_candidate_id)
  ) then raise exception 'Narrow audited Admin profile projection returned no target row.'; end if;

  if not exists (
    select 1 from public.admin_audit_log l
    where l.entity_id = v_ids.recruiter_app_id
      and l.action = 'application_status_changed'
      and l.details ->> 'previous_status' = 'pending'
      and l.details ->> 'new_status' = 'shortlisted'
      and l.details ->> 'actor_type' = 'recruiter'
  ) then raise exception 'Recruiter status transition audit record is missing.'; end if;

  if not exists (
    select 1 from public.admin_list_candidate_applications(v_ids.other_candidate_id, 20, 0)
    where status = 'hired'
  ) then raise exception 'Narrow audited Admin application projection returned no target rows.'; end if;
end;
$admin_checks$;
reset role;

update auth.users set email_confirmed_at = now()
where id = (select unconfirmed_candidate_id from phase2_test_ids);

select set_config('request.jwt.claim.sub',
  (select admin_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select admin_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
do $admin_approval$
declare v_ids phase2_test_ids%rowtype;
begin
  select * into v_ids from phase2_test_ids;
  perform public.review_recruiter_request(v_ids.unconfirmed_request_id, 'approved', 'synthetic staging');
  if not exists (
    select 1 from public.user_roles
    where user_id = v_ids.unconfirmed_candidate_id and role = 'recruiter'
  ) then raise exception 'Confirmed recruiter approval did not add membership.'; end if;
  perform public.admin_set_account_status(
    v_ids.other_candidate_id, 'suspended', 'security_concern'
  );
end;
$admin_approval$;
reset role;

-- Suspended candidate loses effective role-backed visibility with an old JWT.
select set_config('request.jwt.claim.sub',
  (select other_candidate_id::text from phase2_test_ids), true);
select set_config('request.jwt.claims', json_build_object(
  'sub', (select other_candidate_id::text from phase2_test_ids),
  'role', 'authenticated', 'aud', 'authenticated'
)::text, true);
set local role authenticated;
do $suspended_checks$
declare v_count integer;
begin
  select count(*) into v_count from public.applications;
  if v_count <> 0 then raise exception 'Suspended candidate retained application access.'; end if;
  select count(*) into v_count from public.user_roles where user_id = auth.uid();
  if v_count <> 0 then raise exception 'Suspended user retained private membership access.'; end if;
end;
$suspended_checks$;
reset role;

select set_config('request.jwt.claim.sub', '', true);
select set_config('request.jwt.claims', '{}', true);
do $assert_no_test_identity$
begin
  if auth.uid() is not null then
    raise exception 'JWT identity remained set after staging assertions.';
  end if;
end;
$assert_no_test_identity$;

rollback;
