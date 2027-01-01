-- RecruitFlow staged multi-role and administration migration.
-- PROPOSAL ONLY: do not apply until live baseline and application migration
-- have been reconciled and tested in staging.

begin;

alter table public.profiles
  add column if not exists account_status text not null default 'active';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_account_status_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_account_status_check
      check (account_status in ('active', 'suspended'));
  end if;
end;
$$;

alter table public.profiles
  drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check
  check (role in ('candidate', 'recruiter', 'admin'));

create table if not exists public.user_roles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null check (role in ('candidate', 'recruiter', 'admin')),
  created_at timestamptz not null default now(),
  created_by uuid references public.profiles(id) on delete set null,
  unique (user_id, role)
);

create table if not exists public.recruiter_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  requested_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null,
  decision_note text,
  retry_allowed_at timestamptz
);

create unique index if not exists recruiter_requests_one_pending_per_user
on public.recruiter_requests (user_id)
where status = 'pending';

create table if not exists public.admin_audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_user_id uuid references public.profiles(id) on delete set null,
  target_user_id uuid references public.profiles(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists admin_audit_log_created_idx
on public.admin_audit_log (created_at desc);

-- Preserve every existing single-role assignment as an initial membership.
insert into public.user_roles (user_id, role)
select id, role
from public.profiles
where role in ('candidate', 'recruiter')
on conflict (user_id, role) do nothing;

-- Preserve existing recruiter-intent metadata as requests, never as grants.
insert into public.recruiter_requests (user_id)
select p.id
from public.profiles p
join auth.users au on au.id = p.id
where lower(coalesce(au.raw_user_meta_data ->> 'requested_role', '')) = 'recruiter'
  and not exists (
    select 1
    from public.user_roles ur
    where ur.user_id = p.id
      and ur.role = 'recruiter'
  )
  and not exists (
    select 1
    from public.recruiter_requests rr
    where rr.user_id = p.id
      and rr.status = 'pending'
  );

-- Future signups create Candidate membership in addition to the legacy profile.
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name, role)
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'full_name', ''),
    'candidate'
  )
  on conflict (id) do nothing;

  insert into public.user_roles (user_id, role)
  values (new.id, 'candidate')
  on conflict (user_id, role) do nothing;

  if lower(coalesce(new.raw_user_meta_data ->> 'requested_role', '')) = 'recruiter' then
    insert into public.recruiter_requests (user_id)
    values (new.id)
    on conflict do nothing;
  end if;

  return new;
end;
$$;

revoke all on function private.handle_new_user()
  from public, anon, authenticated;

create or replace function public.has_active_role(target_role text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.user_roles ur
    join public.profiles p on p.id = ur.user_id
    where ur.user_id = (select auth.uid())
      and ur.role = target_role
      and p.account_status = 'active'
  );
$$;

revoke all on function public.has_active_role(text)
  from public, anon, authenticated;
grant execute on function public.has_active_role(text) to authenticated;

-- Retire legacy private role helpers after replacing every policy that used
-- them. Only the reviewed public active-role predicate remains callable.
revoke all on function private.is_candidate() from public, anon, authenticated;
revoke all on function private.is_recruiter() from public, anon, authenticated;
revoke all on function private.has_applied_to_job(uuid) from public, anon, authenticated;
revoke all on function private.set_updated_at() from public, anon, authenticated;

create or replace function private.assert_active_admin()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not public.has_active_role('admin') then
    raise exception using
      errcode = '42501',
      message = 'Active Admin access is required.';
  end if;
end;
$$;
revoke all on function private.assert_active_admin()
  from public, anon, authenticated;

create or replace function public.admin_list_candidate_profile(p_candidate_id uuid)
returns table (
  id uuid,
  full_name text,
  account_status text,
  role_memberships text[]
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.assert_active_admin();
  return query
  select
    p.id,
    p.full_name,
    p.account_status,
    array(
      select ur.role
      from public.user_roles ur
      where ur.user_id = p.id
      order by ur.role
    )
  from public.profiles p
  where p.id = p_candidate_id
    and exists (
      select 1 from public.user_roles ur
      where ur.user_id = p.id and ur.role = 'candidate'
    );

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  ) values (
    (select auth.uid()), p_candidate_id, 'candidate_profile_read',
    'profile', p_candidate_id, jsonb_build_object(
      'actor_type', 'admin',
      'fields', array['id','full_name','account_status','role_memberships']
    )
  );
end;
$$;
create or replace function public.admin_list_candidate_applications(
  p_candidate_id uuid,
  p_limit integer default 50,
  p_offset integer default 0
)
returns table (
  id uuid,
  job_id uuid,
  status text,
  applied_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.assert_active_admin();
  if p_limit is null or p_limit < 1 or p_limit > 100
     or p_offset is null or p_offset < 0 then
    raise exception using errcode = '22023', message = 'Invalid pagination.';
  end if;

  return query
  select
    a.id,
    a.job_id,
    a.status,
    a.created_at
  from public.applications a
  where a.candidate_id = p_candidate_id
    and exists (
      select 1 from public.user_roles ur
      where ur.user_id = p_candidate_id and ur.role = 'candidate'
    )
  order by a.created_at desc, a.id
  limit p_limit offset p_offset;

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  ) values (
    (select auth.uid()), p_candidate_id, 'candidate_applications_read',
    'application', null, jsonb_build_object(
      'actor_type', 'admin',
      'fields', array['id','job_id','status','applied_at'],
      'limit', p_limit,
      'offset', p_offset
    )
  );
end;
$$;
revoke all on function public.admin_list_candidate_profile(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_list_candidate_applications(uuid, integer, integer)
  from public, anon, authenticated;
grant execute on function public.admin_list_candidate_profile(uuid) to authenticated;
grant execute on function public.admin_list_candidate_applications(uuid, integer, integer) to authenticated;

-- Direct status changes are limited to the reviewed recruiter/Admin transition graph.
create or replace function private.validate_application_status_transition()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    if new.status = 'withdrawn' then
      if not (
        old.status in ('pending', 'shortlisted')
        and public.has_active_role('candidate')
        and new.candidate_id = (select auth.uid())
      ) then
        raise exception using
          errcode = '42501',
          message = 'Only the candidate can withdraw pending or shortlisted applications.';
      end if;
    elsif public.has_active_role('admin')
       or (public.has_active_role('recruiter') and not public.has_active_role('admin')) then
      if not (
        (old.status = 'pending' and new.status in ('shortlisted', 'rejected'))
        or (old.status = 'shortlisted' and new.status in ('rejected', 'hired'))
      ) then
        raise exception using
          errcode = '42501',
          message = 'Application status transition is not permitted.';
      end if;
    else
      raise exception using
        errcode = '42501',
        message = 'Application status changes require recruiter or admin access.';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.validate_application_status_transition()
  from public, anon, authenticated;

create or replace function public.withdraw_application(p_application_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null or not public.has_active_role('candidate') then
    raise exception using errcode = '42501',
      message = 'Active candidate access is required.';
  end if;

  update public.applications
  set status = 'withdrawn'
  where id = p_application_id
    and candidate_id = v_user_id
    and status in ('pending', 'shortlisted');
  if not found then
    raise exception using errcode = 'P0002',
      message = 'Eligible application not found.';
  end if;
end;
$$;
revoke all on function public.withdraw_application(uuid)
  from public, anon, authenticated;
grant execute on function public.withdraw_application(uuid) to authenticated;

create or replace function public.admin_set_application_status(
  p_application_id uuid,
  p_status text,
  p_reason_code text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old_status text;
begin
  if (select auth.uid()) is null or not public.has_active_role('admin') then
    raise exception using errcode = '42501', message = 'Active Admin access is required.';
  end if;
  if p_status is null or p_status not in ('pending','shortlisted','rejected','hired','withdrawn') then
    raise exception using errcode = '22023', message = 'Invalid application status.';
  end if;
  if p_reason_code is null or p_reason_code not in ('correction','policy_review','other') then
    raise exception using errcode = '22023', message = 'A valid reason code is required.';
  end if;

  select status into v_old_status
  from public.applications
  where id = p_application_id
  for update;
  if not found then
    raise exception using errcode = 'P0002', message = 'Application not found.';
  end if;
  if not (
    (v_old_status = 'pending' and p_status in ('shortlisted','rejected'))
    or (v_old_status = 'shortlisted' and p_status in ('rejected','hired'))
  ) then
    raise exception using errcode = '42501', message = 'Application status transition is not permitted.';
  end if;

  update public.applications set status = p_status where id = p_application_id;
  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  ) values (
    (select auth.uid()), null, 'admin_application_status_reason',
    'application', p_application_id,
    jsonb_build_object(
      'actor_type', 'admin',
      'previous_status', v_old_status,
      'new_status', p_status,
      'reason_code', p_reason_code
    )
  );
end;
$$;
revoke all on function public.admin_set_application_status(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_set_application_status(uuid, text, text)
  to authenticated;

-- Ensure every inserted Admin also receives Candidate and Recruiter memberships.
create or replace function private.ensure_admin_capabilities()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'admin' then
    insert into public.user_roles (user_id, role, created_by)
    values
      (new.user_id, 'candidate', new.created_by),
      (new.user_id, 'recruiter', new.created_by)
    on conflict (user_id, role) do nothing;
  end if;
  return null;
end;
$$;
revoke all on function private.ensure_admin_capabilities()
  from public, anon, authenticated;

drop trigger if exists user_roles_ensure_admin_capabilities
  on public.user_roles;
create trigger user_roles_ensure_admin_capabilities
after insert on public.user_roles
for each row execute function private.ensure_admin_capabilities();

-- Prevent direct removal of Candidate/Recruiter memberships from an Admin.
create or replace function private.protect_admin_capabilities()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.role in ('candidate', 'recruiter')
     and exists (
       select 1
       from public.user_roles ur
       where ur.user_id = old.user_id
         and ur.role = 'admin'
     ) then
    raise exception using
      errcode = '42501',
      message = 'Candidate and recruiter memberships are required by an admin.';
  end if;
  return old;
end;
$$;
revoke all on function private.protect_admin_capabilities()
  from public, anon, authenticated;

drop trigger if exists user_roles_protect_admin_capabilities
  on public.user_roles;
create trigger user_roles_protect_admin_capabilities
before delete on public.user_roles
for each row execute function private.protect_admin_capabilities();

-- Keep the legacy compatibility field synchronized with membership precedence.
create or replace function private.sync_legacy_profile_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid;
  v_role text;
begin
  if tg_op = 'DELETE' then
    v_user_id := old.user_id;
  else
    v_user_id := new.user_id;
  end if;

  select case
    when exists (
      select 1 from public.user_roles ur
      where ur.user_id = v_user_id and ur.role = 'admin'
    ) then 'admin'
    when exists (
      select 1 from public.user_roles ur
      where ur.user_id = v_user_id and ur.role = 'recruiter'
    ) then 'recruiter'
    else 'candidate'
  end into v_role;

  update public.profiles
  set role = v_role
  where id = v_user_id;

  return null;
end;
$$;
revoke all on function private.sync_legacy_profile_role()
  from public, anon, authenticated;

drop trigger if exists user_roles_sync_legacy_profile_role_insert
  on public.user_roles;
create trigger user_roles_sync_legacy_profile_role_insert
after insert on public.user_roles
for each row execute function private.sync_legacy_profile_role();

drop trigger if exists user_roles_sync_legacy_profile_role_delete
  on public.user_roles;
create trigger user_roles_sync_legacy_profile_role_delete
after delete on public.user_roles
for each row execute function private.sync_legacy_profile_role();

-- Append-only audit table protection.
alter table public.user_roles enable row level security;
alter table public.recruiter_requests enable row level security;
alter table public.admin_audit_log enable row level security;

revoke all on table public.user_roles,
  public.recruiter_requests,
  public.admin_audit_log
  from public, anon, authenticated;

drop policy if exists user_roles_read_self_or_admin on public.user_roles;
create policy user_roles_read_self_or_admin
on public.user_roles for select to authenticated
using (
  (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = user_roles.user_id and p.account_status = 'active'
    )
  )
  or (select public.has_active_role('admin'))
);

drop policy if exists recruiter_requests_read_self_or_admin on public.recruiter_requests;
create policy recruiter_requests_read_self_or_admin
on public.recruiter_requests for select to authenticated
using (
  (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.profiles p
      where p.id = recruiter_requests.user_id and p.account_status = 'active'
    )
  )
  or (select public.has_active_role('admin'))
);

drop policy if exists admin_audit_read_admin on public.admin_audit_log;
create policy admin_audit_read_admin
on public.admin_audit_log for select to authenticated
using ((select public.has_active_role('admin')));

-- Existing table policies are replaced by membership-aware equivalents.
drop policy if exists profiles_select_self_or_recruiter_applicant
  on public.profiles;
drop policy if exists profiles_select_self_recruiter_applicant
  on public.profiles;
create policy profiles_select_self_recruiter_applicant
on public.profiles for select to authenticated
using (
  (id = (select auth.uid()) and account_status = 'active')
  or (
    (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
    and exists (
      select 1
      from public.applications a
      join public.jobs j on j.id = a.job_id
      where a.candidate_id = profiles.id
        and j.recruiter_id = (select auth.uid())
    )
  )
);

drop policy if exists profiles_update_self
  on public.profiles;
create policy profiles_update_self
on public.profiles for update to authenticated
using (
  id = (select auth.uid())
  and account_status = 'active'
)
with check (
  id = (select auth.uid())
  and account_status = 'active'
);

drop policy if exists jobs_open_or_recruiter_owned
  on public.jobs;
drop policy if exists jobs_open_recruiter_or_admin on public.jobs;
create policy jobs_open_recruiter_or_admin
on public.jobs for select to authenticated
using (
  status = 'open'
  or (select public.has_active_role('admin'))
  or (
    (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
    and recruiter_id = (select auth.uid())
  )
);

drop policy if exists jobs_recruiter_insert_own
  on public.jobs;
create policy jobs_recruiter_insert_own
on public.jobs for insert to authenticated
with check (
  (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
  and recruiter_id = (select auth.uid())
);

drop policy if exists jobs_admin_insert_all on public.jobs;
create policy jobs_admin_insert_all
on public.jobs for insert to authenticated
with check (
  (select public.has_active_role('admin'))
  and exists (
    select 1
    from public.user_roles ur
    join public.profiles p on p.id = ur.user_id
    where ur.user_id = jobs.recruiter_id
      and ur.role in ('recruiter', 'admin')
      and p.account_status = 'active'
  )
);

drop policy if exists jobs_recruiter_update_own
  on public.jobs;
create policy jobs_recruiter_update_own
on public.jobs for update to authenticated
using (
  (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
  and recruiter_id = (select auth.uid())
)
with check (
  (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
  and recruiter_id = (select auth.uid())
);

drop policy if exists jobs_admin_update_all on public.jobs;
create policy jobs_admin_update_all
on public.jobs for update to authenticated
using ((select public.has_active_role('admin')))
with check ((select public.has_active_role('admin')));

drop policy if exists jobs_recruiter_delete_own
  on public.jobs;
drop policy if exists jobs_admin_delete_all on public.jobs;
revoke delete on table public.jobs from public, anon, authenticated;

drop policy if exists applications_candidate_or_job_recruiter_read
  on public.applications;
drop policy if exists applications_candidate_apply_to_open_job
  on public.applications;
create policy applications_candidate_apply_to_open_job
on public.applications for insert to authenticated
with check (
  (select public.has_active_role('candidate'))
  and candidate_id = (select auth.uid())
  and exists (
    select 1 from public.jobs j
    where j.id = applications.job_id and j.status = 'open'
  )
);

drop policy if exists applications_candidate_recruiter_read
  on public.applications;
create policy applications_candidate_recruiter_read
on public.applications for select to authenticated
using (
  (
    candidate_id = (select auth.uid())
    and (select public.has_active_role('candidate'))
  )
  or (
    (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
    and exists (
      select 1
      from public.jobs j
      where j.id = applications.job_id
        and j.recruiter_id = (select auth.uid())
    )
  )
);

drop policy if exists applications_recruiter_update_own_job
  on public.applications;
create policy applications_recruiter_update_own_job
on public.applications for update to authenticated
using (
  (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
  and exists (
    select 1
    from public.jobs j
    where j.id = applications.job_id
      and j.recruiter_id = (select auth.uid())
  )
)
with check (
  (select (public.has_active_role('recruiter') and not public.has_active_role('admin')))
  and exists (
    select 1
    from public.jobs j
    where j.id = applications.job_id
      and j.recruiter_id = (select auth.uid())
  )
  and status in ('pending', 'shortlisted', 'rejected', 'hired')
);

drop policy if exists applications_admin_update_all on public.applications;
drop policy if exists applications_recruiter_delete_own on public.applications;
drop policy if exists applications_admin_delete_all on public.applications;
revoke delete on table public.applications from public, anon, authenticated;

grant select on table public.user_roles,
  public.recruiter_requests,
  public.admin_audit_log
  to authenticated;

-- Recruiter request submission. Existing pending requests return the same ID.
create or replace function public.request_recruiter_access()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_request_id uuid;
begin
  if v_user_id is null
     or not public.has_active_role('candidate')
     or (public.has_active_role('recruiter') and not public.has_active_role('admin'))
     or public.has_active_role('admin') then
    raise exception using
      errcode = '42501',
      message = 'An active candidate account is required.';
  end if;

  select id into v_request_id
  from public.recruiter_requests
  where user_id = v_user_id
    and status = 'pending'
  order by requested_at desc
  limit 1;

  if found then
    return v_request_id;
  end if;

  select id into v_request_id
  from public.recruiter_requests
  where user_id = v_user_id
    and status = 'rejected'
    and reviewed_at is not null
    and coalesce(retry_allowed_at, reviewed_at + interval '30 days') > now()
  order by requested_at desc
  limit 1;

  if found then
    raise exception using
      errcode = '55000',
      message = 'A rejected request may be resubmitted after the retry period.';
  end if;

  insert into public.recruiter_requests (user_id)
  values (v_user_id)
  returning id into v_request_id;

  return v_request_id;
exception
  when unique_violation then
    select id into v_request_id
    from public.recruiter_requests
    where user_id = v_user_id
      and status = 'pending'
    order by requested_at desc
    limit 1;
    if v_request_id is not null then
      return v_request_id;
    end if;
    raise;
end;
$$;

revoke all on function public.request_recruiter_access()
  from public, anon, authenticated;
grant execute on function public.request_recruiter_access() to authenticated;

-- Admin-only recruiter request review. Approval adds Recruiter only.
create or replace function public.review_recruiter_request(
  p_request_id uuid,
  p_decision text,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_user_id uuid;
begin
  if v_actor is null or not public.has_active_role('admin') then
    raise exception using
      errcode = '42501',
      message = 'Admin access is required.';
  end if;

  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception using
      errcode = '22023',
      message = 'Decision must be approved or rejected.';
  end if;

  select user_id into v_user_id
  from public.recruiter_requests
  where id = p_request_id
    and status = 'pending'
  for update;

  if not found then
    raise exception using
      errcode = 'P0002',
      message = 'Pending request not found.';
  end if;

  if v_user_id = v_actor then
    raise exception using
      errcode = '42501',
      message = 'An administrator cannot approve or reject their own request.';
  end if;

  if not exists (
    select 1
    from public.profiles p
    join auth.users au on au.id = p.id
    where p.id = v_user_id
      and p.account_status = 'active'
      and au.email_confirmed_at is not null
  ) then
    raise exception using
      errcode = '42501',
      message = 'The target account must be active and email-confirmed.';
  end if;

  update public.recruiter_requests
  set status = p_decision,
      reviewed_at = now(),
      reviewed_by = v_actor,
      decision_note = p_note,
      retry_allowed_at = case
        when p_decision = 'rejected' then now() + interval '30 days'
        else null
      end
  where id = p_request_id;

  if p_decision = 'approved' then
    insert into public.user_roles (user_id, role, created_by)
    values (v_user_id, 'recruiter', v_actor)
    on conflict (user_id, role) do nothing;
  end if;

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  )
  values (
    v_actor,
    v_user_id,
    'recruiter_request_' || p_decision,
    'recruiter_request',
    p_request_id,
    jsonb_build_object('actor_type', 'admin', 'decision', p_decision)
  );
end;
$$;

revoke all on function public.review_recruiter_request(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.review_recruiter_request(uuid, text, text)
  to authenticated;

-- Admin-only account suspension. Auth ban/unban is performed separately.
create or replace function public.admin_set_account_status(
  p_user_id uuid,
  p_status text,
  p_reason_code text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_old_status text;
  v_active_admins bigint;
begin
  if v_actor is null or not public.has_active_role('admin') then
    raise exception using
      errcode = '42501',
      message = 'Admin access is required.';
  end if;

  if p_status is null or p_status not in ('active', 'suspended') then
    raise exception using
      errcode = '22023',
      message = 'Status must be active or suspended.';
  end if;

  if p_status = 'suspended'
     and (p_reason_code is null or p_reason_code not in (
       'policy_violation',
       'security_concern',
       'user_request',
       'other'
     )) then
    raise exception using
      errcode = '22023',
      message = 'A valid suspension reason code is required.';
  end if;

  select account_status into v_old_status
  from public.profiles
  where id = p_user_id
  for update;

  if not found then
    raise exception using
      errcode = 'P0002',
      message = 'Profile not found.';
  end if;

  if v_old_status = p_status then
    return;
  end if;

  if p_status = 'suspended'
     and exists (
       select 1
       from public.user_roles
       where user_id = p_user_id
         and role = 'admin'
     ) then
    perform pg_advisory_xact_lock(161803398, 314159265);

    select count(*) into v_active_admins
    from public.user_roles ur
    join public.profiles p on p.id = ur.user_id
    where ur.role = 'admin'
      and p.account_status = 'active';

    if v_active_admins <= 1 then
      raise exception using
        errcode = '42501',
        message = 'The last active admin cannot be suspended.';
    end if;
  end if;

  update public.profiles
  set account_status = p_status
  where id = p_user_id;

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  )
  values (
    v_actor,
    p_user_id,
    'account_status_changed',
    'profile',
    p_user_id,
    jsonb_build_object(
      'actor_type', 'admin',
      'from', v_old_status,
      'to', p_status,
      'reason_code', p_reason_code
    )
  );
end;
$$;

revoke all on function public.admin_set_account_status(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_set_account_status(uuid, text, text)
  to authenticated;

-- Recruiter membership removal is only allowed for non-Admin accounts.
create or replace function public.admin_revoke_recruiter_access(
  p_user_id uuid,
  p_reason_code text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if v_actor is null or not public.has_active_role('admin') then
    raise exception using
      errcode = '42501',
      message = 'Admin access is required.';
  end if;

  if p_reason_code is null or p_reason_code not in (
    'policy_violation',
    'security_concern',
    'user_request',
    'other'
  ) then
    raise exception using
      errcode = '22023',
      message = 'A valid reason code is required.';
  end if;

  if exists (
    select 1
    from public.user_roles
    where user_id = p_user_id
      and role = 'admin'
  ) then
    raise exception using
      errcode = '42501',
      message = 'Admin recruiter capability cannot be revoked while admin membership exists.';
  end if;

  delete from public.user_roles
  where user_id = p_user_id
    and role = 'recruiter';

  if not found then
    raise exception using
      errcode = 'P0002',
      message = 'Recruiter membership not found.';
  end if;

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  )
  values (
    v_actor,
    p_user_id,
    'recruiter_access_revoked',
    'user_roles',
    p_user_id,
    jsonb_build_object('actor_type', 'admin', 'reason_code', p_reason_code)
  );
end;
$$;

revoke all on function public.admin_revoke_recruiter_access(uuid, text)
  from public, anon, authenticated;
grant execute on function public.admin_revoke_recruiter_access(uuid, text)
  to authenticated;

-- Record authenticated role-membership changes. SQL-owner bootstrap operations
-- use no auth.uid() actor and should record an owner/bootstrap audit separately.
create or replace function private.audit_role_membership_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid;
  v_user_id uuid;
  v_role text;
  v_action text;
  v_actor_type text;
begin
  v_actor := (select auth.uid());
  if tg_op = 'INSERT' then
    v_user_id := new.user_id;
    v_role := new.role;
    v_action := 'role_granted';
  else
    v_user_id := old.user_id;
    v_role := old.role;
    v_action := 'role_revoked';
  end if;

  if v_actor is not null then
    v_actor_type := case
      when public.has_active_role('admin') then 'admin'
      else 'user'
    end;
  else
    v_actor_type := coalesce(
      nullif(current_setting('recruitflow.actor_type', true), ''),
      'trusted_system'
    );
  end if;

  insert into public.admin_audit_log (
    actor_user_id, target_user_id, action, entity_type, entity_id, details
  )
  values (
    v_actor,
    v_user_id,
    v_action,
    'user_roles',
    v_user_id,
    jsonb_build_object(
      'role', v_role,
      'actor_type', v_actor_type
    )
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke all on function private.audit_role_membership_change()
  from public, anon, authenticated;

drop trigger if exists user_roles_audit_membership
  on public.user_roles;
create trigger user_roles_audit_membership
after insert or delete on public.user_roles
for each row execute function private.audit_role_membership_change();

create or replace function private.audit_application_status_transition()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_actor_type text := 'trusted_system';
begin
  if new.status is distinct from old.status then
    if v_actor is not null then
      if public.has_active_role('admin') then
        v_actor_type := 'admin';
      elsif public.has_active_role('recruiter') then
        v_actor_type := 'recruiter';
      elsif public.has_active_role('candidate') then
        v_actor_type := 'candidate';
      else
        v_actor_type := 'user';
      end if;
    end if;
    insert into public.admin_audit_log (
      actor_user_id, target_user_id, action, entity_type, entity_id, details
    ) values (
      v_actor, old.candidate_id, 'application_status_changed', 'application',
      old.id, jsonb_build_object(
        'previous_status', old.status,
        'new_status', new.status,
        'actor_type', v_actor_type
      )
    );
  end if;
  return new;
end;
$$;
revoke all on function private.audit_application_status_transition()
  from public, anon, authenticated;
drop trigger if exists applications_audit_status_transition
  on public.applications;
create trigger applications_audit_status_transition
after update of status on public.applications
for each row execute function private.audit_application_status_transition();

-- Audit privileged job and application mutations without copying cover letters
-- or other sensitive text.
create or replace function private.audit_privileged_table_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_actor_type text;
  v_entity_id uuid;
  v_details jsonb;
begin
  if v_actor is null then
    v_actor_type := coalesce(
      nullif(current_setting('recruitflow.actor_type', true), ''),
      'trusted_system'
    );
  elsif public.has_active_role('admin') then
    v_actor_type := 'admin';
  elsif public.has_active_role('recruiter') then
    v_actor_type := 'recruiter';
  elsif public.has_active_role('candidate') then
    v_actor_type := 'candidate';
  else
    v_actor_type := 'user';
  end if;

  if tg_op = 'DELETE' then
    v_entity_id := old.id;
    v_details := jsonb_build_object(
      'before',
      to_jsonb(old) - 'description' - 'cover_letter',
      'actor_type',
      v_actor_type
    );
  elsif tg_op = 'INSERT' then
    v_entity_id := new.id;
    v_details := jsonb_build_object(
      'after',
      to_jsonb(new) - 'description' - 'cover_letter',
      'actor_type',
      v_actor_type
    );
  else
    v_entity_id := new.id;
    v_details := jsonb_build_object(
      'before',
      to_jsonb(old) - 'description' - 'cover_letter',
      'after',
      to_jsonb(new) - 'description' - 'cover_letter',
      'actor_type',
      v_actor_type
    );
  end if;

  insert into public.admin_audit_log (
    actor_user_id, action, entity_type, entity_id, details
  )
  values (
    v_actor,
    lower(tg_op),
    tg_table_name,
    v_entity_id,
    v_details
  );

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$$;

revoke all on function private.audit_privileged_table_change()
  from public, anon, authenticated;

drop trigger if exists jobs_privileged_audit
  on public.jobs;
create trigger jobs_privileged_audit
after insert or update or delete on public.jobs
for each row execute function private.audit_privileged_table_change();

create or replace function private.prevent_historical_record_delete()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception using
    errcode = '42501',
    message = 'Historical jobs and applications must be closed or status-updated, not deleted.';
end;
$$;
revoke all on function private.prevent_historical_record_delete()
  from public, anon, authenticated;
drop trigger if exists jobs_prevent_delete on public.jobs;
create trigger jobs_prevent_delete
before delete on public.jobs
for each row execute function private.prevent_historical_record_delete();
drop trigger if exists applications_prevent_delete on public.applications;
create trigger applications_prevent_delete
before delete on public.applications
for each row execute function private.prevent_historical_record_delete();

drop trigger if exists applications_privileged_audit
  on public.applications;

-- Prevent ordinary users from modifying append-only audit records.
create or replace function private.prevent_admin_audit_mutation()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception using
    errcode = '42501',
    message = 'Audit records are append-only.';
end;
$$;

revoke all on function private.prevent_admin_audit_mutation()
  from public, anon, authenticated;

drop trigger if exists admin_audit_append_only
  on public.admin_audit_log;
create trigger admin_audit_append_only
before update or delete on public.admin_audit_log
for each row execute function private.prevent_admin_audit_mutation();

-- Initial Admin bootstrap is owner-only and must be run separately by the
-- Supabase project owner after verifying the exact Auth UUID.
-- It is intentionally not a public function or migration RPC.

commit;
