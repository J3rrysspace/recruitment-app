-- RecruitFlow staged application-security migration.
-- PROPOSAL ONLY: do not run against production.
-- Applies only after the reconciled live baseline and hosted migration
-- history have been verified. It must be reviewed as a forward migration.

begin;

-- Normalize legacy application statuses and retain the single-row history.
do $status_check$
begin
  if exists (
    select 1
    from public.applications
    where status is null or status not in (
      'submitted',
      'under_review',
      'interview',
      'offer',
      'rejected',
      'pending',
      'shortlisted',
      'hired',
      'withdrawn'
    )
  ) then
    raise exception
      'Unknown application status found. Migration stopped before status normalization.';
  end if;
end;
$status_check$;

alter table public.profiles
  add column if not exists account_status text not null default 'active';

do $account_status_check$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_account_status_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_account_status_check
      check (account_status in ('active', 'suspended'));
  end if;
end;
$account_status_check$;

alter table public.applications
  drop constraint if exists applications_status_check;

update public.applications
set status = case
  when status in ('submitted', 'under_review') then 'pending'
  when status = 'interview' then 'shortlisted'
  when status = 'offer' then 'hired'
  when status in ('pending', 'shortlisted', 'rejected', 'hired', 'withdrawn') then status
end
where status in (
  'submitted', 'under_review', 'interview', 'offer', 'rejected',
  'pending', 'shortlisted', 'hired', 'withdrawn'
);

alter table public.applications
  alter column status set default 'pending',
  add constraint applications_status_check
  check (status in ('pending', 'shortlisted', 'rejected', 'hired', 'withdrawn'));

-- Preserve application history when a job or profile is removed. Reconcile
-- these exact FK names against staging before applying this proposal.
alter table public.applications
  drop constraint if exists applications_job_id_fkey,
  drop constraint if exists applications_candidate_id_fkey;
alter table public.applications
  add constraint applications_job_id_fkey
    foreign key (job_id) references public.jobs(id) on delete restrict,
  add constraint applications_candidate_id_fkey
    foreign key (candidate_id) references public.profiles(id) on delete restrict;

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
        and new.candidate_id = (select auth.uid())
        and exists (
          select 1 from public.profiles p
          where p.id = (select auth.uid())
            and p.role = 'candidate'
            and p.account_status = 'active'
        )
      ) then
        raise exception using
          errcode = '42501',
          message = 'Only the active candidate can withdraw a pending or shortlisted application.';
      end if;
    elsif exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid())
        and p.role = 'recruiter'
        and p.account_status = 'active'
    ) then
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
        message = 'Application status changes require recruiter access or the dedicated withdrawal RPC.';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.validate_application_status_transition()
  from public, anon, authenticated;

drop trigger if exists applications_validate_status_transition
  on public.applications;
create trigger applications_validate_status_transition
before update of status on public.applications
for each row execute function private.validate_application_status_transition();

-- Application identity is immutable after insertion.
create or replace function private.prevent_application_identity_change()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.job_id is distinct from old.job_id
     or new.candidate_id is distinct from old.candidate_id then
    raise exception using
      errcode = '42501',
      message = 'Application job and candidate cannot be changed.';
  end if;
  return new;
end;
$$;

drop trigger if exists applications_identity_immutable on public.applications;
create trigger applications_identity_immutable
before update on public.applications
for each row execute function private.prevent_application_identity_change();
revoke all on function private.prevent_application_identity_change()
  from public, anon, authenticated;

-- Force candidate ownership and pending initial status at the database boundary.
create or replace function private.normalize_application_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is not null then
    new.candidate_id := (select auth.uid());
  end if;
  new.status := 'pending';
  return new;
end;
$$;

revoke all on function private.normalize_application_insert()
  from public, anon, authenticated;

drop trigger if exists applications_normalize_insert on public.applications;
create trigger applications_normalize_insert
before insert on public.applications
for each row execute function private.normalize_application_insert();

-- Restrict application column privileges to status updates only for authorized
-- application workflows. Candidate submission receives only insert columns.
revoke insert on table public.applications from authenticated;
revoke insert (
  id, job_id, candidate_id, cover_letter, status, created_at, updated_at
) on table public.applications from authenticated;
grant insert (job_id, candidate_id, cover_letter)
  on table public.applications to authenticated;

revoke update on table public.applications from authenticated;
revoke update (
  id, job_id, candidate_id, cover_letter, status, created_at, updated_at
) on table public.applications from authenticated;
grant update (status) on table public.applications to authenticated;

revoke delete on table public.applications from public, anon, authenticated;

-- Candidate INSERT policy.
drop policy if exists applications_candidate_apply_to_open_job
  on public.applications;
create policy applications_candidate_apply_to_open_job
on public.applications for insert to authenticated
with check (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'candidate'
      and p.account_status = 'active'
  )
  and candidate_id = (select auth.uid())
  and exists (
    select 1
    from public.jobs j
    where j.id = applications.job_id
      and j.status = 'open'
  )
);

-- Recruiter UPDATE policy. Identity changes are blocked by the trigger.
drop policy if exists applications_recruiter_update_own_job
  on public.applications;
create policy applications_recruiter_update_own_job
on public.applications for update to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'recruiter'
      and p.account_status = 'active'
  )
  and exists (
    select 1
    from public.jobs j
    where j.id = applications.job_id
      and j.recruiter_id = (select auth.uid())
  )
)
with check (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'recruiter'
      and p.account_status = 'active'
  )
  and exists (
    select 1
    from public.jobs j
    where j.id = applications.job_id
      and j.recruiter_id = (select auth.uid())
  )
  and (
    (status = 'withdrawn' and false)
    or status in ('pending', 'shortlisted', 'rejected', 'hired')
  )
);

-- Candidates preserve application history by changing to withdrawn.
create or replace function public.withdraw_application(p_application_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null or not exists (
    select 1 from public.profiles p
    where p.id = v_user_id
      and p.role = 'candidate'
      and p.account_status = 'active'
  ) then
    raise exception using
      errcode = '42501',
      message = 'Active candidate access is required.';
  end if;

  update public.applications
  set status = 'withdrawn'
  where id = p_application_id
    and candidate_id = v_user_id
    and status in ('pending', 'shortlisted');

  if not found then
    raise exception using
      errcode = 'P0002',
      message = 'Eligible application not found.';
  end if;
end;
$$;

revoke all on function public.withdraw_application(uuid)
  from public, anon, authenticated;
grant execute on function public.withdraw_application(uuid) to authenticated;

-- Remove incompatible DELETE-based withdrawal policy if completion was applied.
drop policy if exists applications_candidate_withdraw
  on public.applications;

commit;
