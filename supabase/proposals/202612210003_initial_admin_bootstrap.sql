-- RecruitFlow initial Admin bootstrap — separate owner-authorized operation.
-- PROPOSAL ONLY: verify the exact Auth UUID and run only after the Phase 2
-- migrations have been reconciled and applied in disposable staging.
-- This is a one-time owner SQL script, not an RPC.

begin;
select pg_advisory_xact_lock(161803398, 271828182);
select set_config('recruitflow.actor_type', 'owner_bootstrap', true);

do $bootstrap$
declare
  v_user_id uuid := '<VERIFIED_AUTH_USER_UUID>'::uuid;
  v_had_target_admin boolean;
begin
  if exists (
    select 1 from public.user_roles
    where role = 'admin' and user_id <> v_user_id
  ) then
    raise exception 'A different Admin is already provisioned; refusing duplicate bootstrap.';
  end if;

  if not exists (
    select 1
    from public.profiles p
    join auth.users au on au.id = p.id
    where p.id = v_user_id
      and p.account_status = 'active'
      and au.email_confirmed_at is not null
  ) then
    raise exception 'Target must be an existing active profile with a confirmed email.';
  end if;

  select exists (
    select 1 from public.user_roles where user_id = v_user_id and role = 'admin'
  ) into v_had_target_admin;

  insert into public.user_roles (user_id, role, created_by)
  values
    (v_user_id, 'candidate', null),
    (v_user_id, 'recruiter', null),
    (v_user_id, 'admin', null)
  on conflict (user_id, role) do nothing;

  if (
    select count(*) from public.user_roles
    where user_id = v_user_id and role in ('candidate', 'recruiter', 'admin')
  ) <> 3 then
    raise exception 'Initial Admin memberships were not all created.';
  end if;

  if not v_had_target_admin then
    insert into public.admin_audit_log (
      actor_user_id, target_user_id, action, entity_type, entity_id, details
    ) values (
      null, v_user_id, 'initial_admin_bootstrap', 'user_roles', v_user_id,
      jsonb_build_object(
        'actor_type', 'owner_bootstrap',
        'roles', jsonb_build_array('candidate', 'recruiter', 'admin')
      )
    );
  end if;
end
$bootstrap$;

commit;
