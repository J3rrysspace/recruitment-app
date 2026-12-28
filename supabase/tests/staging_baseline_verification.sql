-- RecruitFlow legacy baseline gate. Catalog-only, transaction read-only.
-- Run after both legacy migrations and before Phase 2 proposals, only after
-- independently verifying the staging project's Dashboard name and reference.
-- This checks the combined schema/definitions; it does not establish migration
-- execution provenance. Keep any manual SQL Editor execution record privately.
-- No application/Auth rows are read.

begin;
set transaction read only;

-- Inventory A: required objects from the two legacy migrations. The final DO
-- block checks these prerequisites and raises if any are missing or mismatched.
with required(schema_name, object_name, expected) as (
  values
    ('schema','public','Supabase public schema'),
    ('schema','private','created by 202610120001_recruitflow.sql'),
    ('schema','auth','Supabase Auth schema'),
    ('role','anon','Supabase anonymous role'),
    ('role','authenticated','Supabase authenticated role'),
    ('table','public.profiles','legacy profiles table'),
    ('table','public.jobs','legacy jobs table'),
    ('table','public.applications','legacy applications table'),
    ('table','auth.users','Supabase Auth users table'),
    ('function','private.set_updated_at()','trigger function; plpgsql; invoker; search_path=""'),
    ('function','private.handle_new_user()','trigger function; plpgsql; SECURITY DEFINER; search_path=""'),
    ('function','private.is_recruiter()','boolean; SQL; STABLE SECURITY DEFINER; search_path=""'),
    ('function','private.is_candidate()','boolean; SQL; STABLE SECURITY DEFINER; search_path=""'),
    ('function','private.has_applied_to_job(uuid)','boolean; SQL; STABLE SECURITY DEFINER; search_path=""'),
    ('function','private.normalize_application_insert()','trigger function from completion migration; plpgsql; SECURITY DEFINER; search_path=""'),
    ('function','auth.uid()','zero-argument UUID function supplied by Supabase Auth'),
    ('constraint','profiles_pkey','profiles(id) primary key'),
    ('constraint','profiles_id_fkey','profiles.id -> auth.users.id ON DELETE CASCADE'),
    ('constraint','profiles_email_key','unique(email)'),
    ('constraint','profiles_role_check','role IN (candidate, recruiter)'),
    ('constraint','jobs_pkey','jobs(id) primary key'),
    ('constraint','jobs_recruiter_id_fkey','jobs.recruiter_id -> profiles.id ON DELETE RESTRICT'),
    ('constraint','jobs_title_check','nonblank title check from legacy migration'),
    ('constraint','jobs_department_check','nonblank department check from legacy migration'),
    ('constraint','jobs_location_check','nonblank location check from legacy migration'),
    ('constraint','jobs_employment_type_check','legacy employment type check'),
    ('constraint','jobs_status_check','draft/open/closed status check'),
    ('constraint','applications_pkey','applications(id) primary key'),
    ('constraint','applications_job_id_fkey','applications.job_id -> jobs.id ON DELETE CASCADE'),
    ('constraint','applications_candidate_id_fkey','applications.candidate_id -> profiles.id ON DELETE CASCADE'),
    ('constraint','applications_one_per_candidate_per_job','unique(job_id, candidate_id)'),
    ('constraint','applications_status_check','completion status check: pending/shortlisted/rejected/hired'),
    ('index','jobs_recruiter_status_created_idx','jobs(recruiter_id, status, created_at DESC)'),
    ('index','jobs_open_created_idx','partial jobs(created_at DESC) WHERE status = open'),
    ('index','applications_candidate_created_idx','applications(candidate_id, created_at DESC)'),
    ('index','applications_job_status_idx','applications(job_id, status)'),
    ('trigger','profiles_set_updated_at','BEFORE UPDATE; private.set_updated_at()'),
    ('trigger','jobs_set_updated_at','BEFORE UPDATE; private.set_updated_at()'),
    ('trigger','applications_set_updated_at','BEFORE UPDATE; private.set_updated_at()'),
    ('trigger','applications_normalize_insert','BEFORE INSERT; private.normalize_application_insert()'),
    ('trigger','on_auth_user_created','AFTER INSERT auth.users; private.handle_new_user()'),
    ('policy','profiles_select_self_or_recruiter_applicant','SELECT authenticated; legacy self/recruiter-applicant predicate'),
    ('policy','profiles_update_self','UPDATE authenticated; id = auth.uid()'),
    ('policy','jobs_public_open','SELECT anon; status = open'),
    ('policy','jobs_open_or_recruiter_owned','SELECT authenticated; legacy open/recruiter/candidate-applied predicate'),
    ('policy','jobs_recruiter_insert_own','INSERT authenticated; legacy recruiter and owner predicate'),
    ('policy','jobs_recruiter_update_own','UPDATE authenticated; legacy recruiter ownership predicate'),
    ('policy','jobs_recruiter_delete_own','DELETE authenticated; legacy recruiter ownership predicate'),
    ('policy','applications_candidate_or_job_recruiter_read','SELECT authenticated; candidate or owning recruiter'),
    ('policy','applications_candidate_apply_to_open_job','INSERT authenticated; candidate owns open-job application'),
    ('policy','applications_candidate_withdraw','DELETE authenticated; candidate pending/shortlisted'),
    ('policy','applications_recruiter_update_own_job','UPDATE authenticated; recruiter owns job')
)
select schema_name, object_name, expected from required order by schema_name, object_name;

-- Inventory B: Phase 2 objects expected absent before proposal execution.
-- Existing objects are reported, never treated as baseline failures here.
with phase2(schema_name, object_name, object_kind) as (
  values
    ('public','user_roles','table'), ('public','recruiter_requests','table'),
    ('public','admin_audit_log','table'),
    ('public','withdraw_application','function'),
    ('public','has_active_role','function'),
    ('public','request_recruiter_access','function'),
    ('public','review_recruiter_request','function'),
    ('public','admin_set_application_status','function'),
    ('public','admin_set_account_status','function'),
    ('public','admin_revoke_recruiter_access','function'),
    ('public','admin_list_candidate_profile','function'),
    ('public','admin_list_candidate_applications','function'),
    ('private','assert_active_admin','function'), ('private','ensure_admin_capabilities','function'),
    ('private','protect_admin_capabilities','function'), ('private','sync_legacy_profile_role','function'),
    ('private','validate_application_status_transition','function'), ('private','prevent_application_identity_change','function'),
    ('private','audit_role_membership_change','function'), ('private','audit_application_status_transition','function'),
    ('private','audit_privileged_table_change','function'), ('private','prevent_historical_record_delete','function'),
    ('private','prevent_admin_audit_mutation','function'),
    ('public','profiles_select_self_recruiter_applicant','policy'),
    ('public','user_roles_read_self_or_admin','policy'),
    ('public','recruiter_requests_read_self_or_admin','policy'),
    ('public','admin_audit_read_admin','policy'),
    ('public','jobs_open_recruiter_or_admin','policy'),
    ('public','jobs_admin_insert_all','policy'), ('public','jobs_admin_update_all','policy'),
    ('public','applications_candidate_recruiter_read','policy'),
    ('public','applications_admin_update_all','policy'), ('public','applications_recruiter_delete_own','policy'),
    ('public','applications_admin_delete_all','policy'), ('public','jobs_admin_delete_all','policy'),
    ('public','user_roles_ensure_admin_capabilities','trigger'),
    ('public','user_roles_protect_admin_capabilities','trigger'),
    ('public','user_roles_sync_legacy_profile_role_insert','trigger'),
    ('public','user_roles_sync_legacy_profile_role_delete','trigger'),
    ('public','user_roles_audit_membership','trigger'),
    ('public','applications_validate_status_transition','trigger'),
    ('public','applications_identity_immutable','trigger'),
    ('public','applications_audit_status_transition','trigger'),
    ('public','applications_prevent_delete','trigger'),
    ('public','jobs_privileged_audit','trigger'), ('public','jobs_prevent_delete','trigger'),
    ('public','admin_audit_append_only','trigger')
)
select p.schema_name, p.object_name, p.object_kind,
  case p.object_kind
    when 'table' then to_regclass(format('%I.%I', p.schema_name, p.object_name)) is not null
    when 'function' then exists (
      select 1 from pg_proc f join pg_namespace n on n.oid=f.pronamespace
      where n.nspname=p.schema_name and f.proname=p.object_name
    )
    when 'policy' then exists (
      select 1 from pg_policies q where q.schemaname=p.schema_name and q.policyname=p.object_name
    )
    when 'trigger' then exists (
      select 1 from pg_trigger t join pg_class c on c.oid=t.tgrelid
      join pg_namespace n on n.oid=c.relnamespace
      where n.nspname=p.schema_name and t.tgname=p.object_name and not t.tgisinternal
    )
  end as exists_before_phase2
from phase2 p order by p.object_kind, p.object_name;

-- Inventory C: optional/environment-dependent items requiring manual review.
select n.nspname as migration_registry_schema, c.relname as registry_name,
       c.relkind, pg_get_userbyid(c.relowner) as owner
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where c.relname in ('schema_migrations','migrations')
  and n.nspname not in ('pg_catalog','information_schema')
order by n.nspname, c.relname;
do $registry_versions_read$
declare v_relation text; v_row record;
begin
  for v_relation in
    select format('%I.%I',n.nspname,c.relname)
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where c.relname in ('schema_migrations','migrations')
      and n.nspname not in ('pg_catalog','information_schema')
      and c.relkind in ('r','p','v','m')
  loop
    for v_row in execute format(
      'select to_jsonb(m)->>''version'' as version, to_jsonb(m)->>''name'' as name from %s m order by 1,2',v_relation
    ) loop
      raise notice 'Migration registry %, version %, name %',v_relation,v_row.version,v_row.name;
    end loop;
  end loop;
end;
$registry_versions_read$;
select extname, extversion from pg_extension
where extname in ('pgcrypto','uuid-ossp') order by extname;

-- Detailed required column report. A false `present` is a hard failure below.
with expected(s,t,c,typ,nullable) as (
 values
 ('public','profiles','id','uuid','NO'),('public','profiles','email','text','NO'),
 ('public','profiles','full_name','text','NO'),('public','profiles','role','text','NO'),
 ('public','profiles','created_at','timestamp with time zone','NO'),('public','profiles','updated_at','timestamp with time zone','NO'),
 ('public','jobs','id','uuid','NO'),('public','jobs','recruiter_id','uuid','NO'),
 ('public','jobs','title','text','NO'),('public','jobs','department','text','NO'),('public','jobs','location','text','NO'),
 ('public','jobs','employment_type','text','NO'),('public','jobs','status','text','NO'),('public','jobs','description','text','NO'),
 ('public','jobs','created_at','timestamp with time zone','NO'),('public','jobs','updated_at','timestamp with time zone','NO'),
 ('public','applications','id','uuid','NO'),('public','applications','job_id','uuid','NO'),
 ('public','applications','candidate_id','uuid','NO'),('public','applications','cover_letter','text','NO'),
 ('public','applications','status','text','NO'),('public','applications','created_at','timestamp with time zone','NO'),
 ('public','applications','updated_at','timestamp with time zone','NO')
)
select e.s as table_schema,e.t as table_name,e.c as column_name,e.typ as expected_type,
       a.data_type as actual_type,e.nullable as expected_nullable,a.is_nullable as actual_nullable,
       a.column_default, (a.column_name is not null and a.data_type=e.typ and a.is_nullable=e.nullable) as matches
from expected e left join information_schema.columns a
 on a.table_schema=e.s and a.table_name=e.t and a.column_name=e.c
order by e.s,e.t,e.c;

-- RLS, policy definitions, constraints, indexes, grants, function metadata and
-- trigger definitions are emitted for manual inspection alongside the gate.
select n.nspname, c.relname, c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced, pg_get_userbyid(c.relowner) as owner
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname in ('profiles','jobs','applications') order by c.relname;
select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check
from pg_policies where schemaname='public' and tablename in ('profiles','jobs','applications')
order by tablename,policyname;
select n.nspname,c.relname,con.conname,con.contype,con.convalidated,pg_get_constraintdef(con.oid,true) as definition
from pg_constraint con join pg_class c on c.oid=con.conrelid join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname in ('profiles','jobs','applications') order by c.relname,con.conname;
select schemaname,tablename,indexname,indexdef from pg_indexes
where schemaname='public' and tablename in ('profiles','jobs','applications') order by tablename,indexname;
select n.nspname,c.relname,case when x.grantee=0 then 'PUBLIC' else r.rolname end as grantee,
       x.privilege_type,x.is_grantable
from pg_class c join pg_namespace n on n.oid=c.relnamespace
cross join lateral aclexplode(coalesce(c.relacl,acldefault('r',c.relowner))) x
left join pg_roles r on r.oid=x.grantee
where n.nspname='public' and c.relname in ('profiles','jobs','applications')
order by c.relname,grantee,x.privilege_type;
select n.nspname,c.relname,a.attname,case when x.grantee=0 then 'PUBLIC' else r.rolname end as grantee,
       x.privilege_type,x.is_grantable
from pg_attribute a join pg_class c on c.oid=a.attrelid join pg_namespace n on n.oid=c.relnamespace
cross join lateral aclexplode(a.attacl) x left join pg_roles r on r.oid=x.grantee
where n.nspname='public' and c.relname in ('profiles','jobs','applications') and a.attnum>0 and not a.attisdropped
order by c.relname,a.attname,grantee,x.privilege_type;
select n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) as args,
       pg_get_function_result(p.oid) as result,p.provolatile,p.prosecdef,p.proconfig,
       pg_get_userbyid(p.proowner) as owner,p.proacl,p.prosrc as function_body_for_manual_review
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where (n.nspname='private' and p.proname in ('set_updated_at','handle_new_user','is_recruiter','is_candidate','has_applied_to_job','normalize_application_insert'))
   or (n.nspname='auth' and p.proname='uid')
order by n.nspname,p.proname,pg_get_function_identity_arguments(p.oid);
select n.nspname,c.relname,t.tgname,pg_get_triggerdef(t.oid,true) as definition,
       pn.nspname as handler_schema,p.proname as handler_name,p.prosecdef,p.proconfig,
       pg_get_userbyid(p.proowner) as handler_owner
from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace
join pg_proc p on p.oid=t.tgfoid join pg_namespace pn on pn.oid=p.pronamespace
where not t.tgisinternal and ((n.nspname='public' and c.relname in ('profiles','jobs','applications'))
  or (n.nspname='auth' and c.relname='users')) order by n.nspname,c.relname,t.tgname;

-- Hard gate: report every mandatory missing/mismatched item, then raise once.
-- Expected definitions below are derived from the two checked-in legacy files.
do $baseline_gate$
declare issues text[] := array[]::text[]; item record; oid_value oid; owner_name text; v_issue text; v_uuid_fn oid; v_default text;
begin
  for item in select * from (values
    ('schema','public'),('schema','private'),('schema','auth'),
    ('role','anon'),('role','authenticated'),
    ('table','public.profiles'),('table','public.jobs'),('table','public.applications'),('table','auth.users')
  ) e(kind,name) loop
    if item.kind='schema' and not exists(select 1 from pg_namespace where nspname=item.name) then issues:=array_append(issues,'MISSING schema '||item.name); end if;
    if item.kind='role' and not exists(select 1 from pg_roles where rolname=item.name) then issues:=array_append(issues,'MISSING role '||item.name); end if;
    if item.kind='table' and to_regclass(item.name) is null then issues:=array_append(issues,'MISSING table '||item.name); end if;
  end loop;

  for item in select * from (values
    ('public','profiles','id','uuid','NO'),('public','profiles','email','text','NO'),('public','profiles','full_name','text','NO'),('public','profiles','role','text','NO'),('public','profiles','created_at','timestamp with time zone','NO'),('public','profiles','updated_at','timestamp with time zone','NO'),
    ('public','jobs','id','uuid','NO'),('public','jobs','recruiter_id','uuid','NO'),('public','jobs','title','text','NO'),('public','jobs','department','text','NO'),('public','jobs','location','text','NO'),('public','jobs','employment_type','text','NO'),('public','jobs','status','text','NO'),('public','jobs','description','text','NO'),('public','jobs','created_at','timestamp with time zone','NO'),('public','jobs','updated_at','timestamp with time zone','NO'),
    ('public','applications','id','uuid','NO'),('public','applications','job_id','uuid','NO'),('public','applications','candidate_id','uuid','NO'),('public','applications','cover_letter','text','NO'),('public','applications','status','text','NO'),('public','applications','created_at','timestamp with time zone','NO'),('public','applications','updated_at','timestamp with time zone','NO'),
    ('auth','users','id','uuid','NO'),('auth','users','email','text','YES'),('auth','users','email_confirmed_at','timestamp with time zone','YES'),('auth','users','raw_user_meta_data','jsonb','YES')
  ) e(s,t,c,typ,nullable) loop
    if not exists(select 1 from information_schema.columns a where a.table_schema=item.s and a.table_name=item.t and a.column_name=item.c and a.data_type=item.typ and a.is_nullable=item.nullable) then
      issues:=array_append(issues,format('MISSING/MISMATCH column %I.%I.%I expected %s nullable=%s',item.s,item.t,item.c,item.typ,item.nullable));
    end if;
  end loop;

  for item in select * from (values
    ('profiles_pkey','p','profiles'),('profiles_email_key','u','profiles'),('profiles_role_check','c','profiles'),('profiles_id_fkey','f','profiles'),
    ('jobs_pkey','p','jobs'),('jobs_recruiter_id_fkey','f','jobs'),('jobs_title_check','c','jobs'),('jobs_department_check','c','jobs'),('jobs_location_check','c','jobs'),('jobs_employment_type_check','c','jobs'),('jobs_status_check','c','jobs'),
    ('applications_pkey','p','applications'),('applications_job_id_fkey','f','applications'),('applications_candidate_id_fkey','f','applications'),('applications_one_per_candidate_per_job','u','applications'),('applications_status_check','c','applications')
  ) e(n,typ,t) loop
    if not exists(select 1 from pg_constraint x join pg_class c on c.oid=x.conrelid join pg_namespace s on s.oid=c.relnamespace where s.nspname='public' and c.relname=item.t and x.conname=item.n and x.contype=item.typ and x.convalidated) then
      issues:=array_append(issues,'MISSING/MISMATCH constraint public.'||item.t||'.'||item.n||' expected type='||item.typ||' and validated');
    end if;
  end loop;
  if exists(select 1 from pg_constraint where conname='jobs_recruiter_id_fkey' and confdeltype<>'r') then issues:=array_append(issues,'MISMATCH jobs_recruiter_id_fkey expected ON DELETE RESTRICT'); end if;
  if exists(select 1 from pg_constraint where conname='profiles_id_fkey' and (confdeltype<>'c' or pg_get_constraintdef(oid,true) not ilike '%references auth.users(id)%')) then issues:=array_append(issues,'MISMATCH profiles_id_fkey expected profiles.id -> auth.users.id ON DELETE CASCADE'); end if;
  if exists(select 1 from pg_constraint where conname='profiles_pkey' and pg_get_constraintdef(oid,true) not ilike '%primary key (id)%') then issues:=array_append(issues,'MISMATCH profiles_pkey expected primary key (id)'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_pkey' and pg_get_constraintdef(oid,true) not ilike '%primary key (id)%') then issues:=array_append(issues,'MISMATCH jobs_pkey expected primary key (id)'); end if;
  if exists(select 1 from pg_constraint where conname='applications_pkey' and pg_get_constraintdef(oid,true) not ilike '%primary key (id)%') then issues:=array_append(issues,'MISMATCH applications_pkey expected primary key (id)'); end if;
  if exists(select 1 from pg_constraint where conname='profiles_email_key' and pg_get_constraintdef(oid,true) not ilike '%unique (email)%') then issues:=array_append(issues,'MISMATCH profiles_email_key expected unique(email)'); end if;
  if exists(select 1 from pg_constraint where conname='applications_one_per_candidate_per_job' and pg_get_constraintdef(oid,true) not ilike '%unique (job_id, candidate_id)%') then issues:=array_append(issues,'MISMATCH applications_one_per_candidate_per_job expected unique(job_id,candidate_id)'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_recruiter_id_fkey' and pg_get_constraintdef(oid,true) not ilike '%foreign key (recruiter_id) references public.profiles(id)%') then issues:=array_append(issues,'MISMATCH jobs_recruiter_id_fkey expected recruiter_id -> public.profiles(id)'); end if;
  if exists(select 1 from pg_constraint where conname='applications_job_id_fkey' and pg_get_constraintdef(oid,true) not ilike '%foreign key (job_id) references public.jobs(id)%') then issues:=array_append(issues,'MISMATCH applications_job_id_fkey expected job_id -> public.jobs(id)'); end if;
  if exists(select 1 from pg_constraint where conname='applications_candidate_id_fkey' and pg_get_constraintdef(oid,true) not ilike '%foreign key (candidate_id) references public.profiles(id)%') then issues:=array_append(issues,'MISMATCH applications_candidate_id_fkey expected candidate_id -> public.profiles(id)'); end if;
  if exists(select 1 from pg_constraint where conname='applications_job_id_fkey' and confdeltype<>'c') then issues:=array_append(issues,'MISMATCH applications_job_id_fkey expected ON DELETE CASCADE'); end if;
  if exists(select 1 from pg_constraint where conname='applications_candidate_id_fkey' and confdeltype<>'c') then issues:=array_append(issues,'MISMATCH applications_candidate_id_fkey expected ON DELETE CASCADE'); end if;
  if exists(select 1 from pg_constraint where conname='profiles_role_check' and (pg_get_constraintdef(oid,true) not ilike '%candidate%' or pg_get_constraintdef(oid,true) not ilike '%recruiter%')) then issues:=array_append(issues,'MISMATCH profiles_role_check expected candidate/recruiter only'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_title_check' and (pg_get_constraintdef(oid,true) not ilike '%title%' or pg_get_constraintdef(oid,true) not ilike '%> 0%')) then issues:=array_append(issues,'MISMATCH jobs_title_check expected nonblank title'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_department_check' and (pg_get_constraintdef(oid,true) not ilike '%department%' or pg_get_constraintdef(oid,true) not ilike '%> 0%')) then issues:=array_append(issues,'MISMATCH jobs_department_check expected nonblank department'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_location_check' and (pg_get_constraintdef(oid,true) not ilike '%location%' or pg_get_constraintdef(oid,true) not ilike '%> 0%')) then issues:=array_append(issues,'MISMATCH jobs_location_check expected nonblank location'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_status_check' and (pg_get_constraintdef(oid,true) not ilike '%draft%' or pg_get_constraintdef(oid,true) not ilike '%open%' or pg_get_constraintdef(oid,true) not ilike '%closed%')) then issues:=array_append(issues,'MISMATCH jobs_status_check expected draft/open/closed'); end if;
  if exists(select 1 from pg_constraint where conname='jobs_employment_type_check' and (pg_get_constraintdef(oid,true) not ilike '%full-time%' or pg_get_constraintdef(oid,true) not ilike '%part-time%' or pg_get_constraintdef(oid,true) not ilike '%contract%' or pg_get_constraintdef(oid,true) not ilike '%internship%')) then issues:=array_append(issues,'MISMATCH jobs_employment_type_check expected legacy employment values'); end if;
  if exists(select 1 from pg_constraint where conname='applications_status_check' and (pg_get_constraintdef(oid,true) not ilike '%pending%' or pg_get_constraintdef(oid,true) not ilike '%shortlisted%' or pg_get_constraintdef(oid,true) not ilike '%rejected%' or pg_get_constraintdef(oid,true) not ilike '%hired%')) then issues:=array_append(issues,'MISMATCH applications_status_check expected completion statuses'); end if;

  v_uuid_fn := to_regprocedure('gen_random_uuid()');
  if v_uuid_fn is null then
    issues:=array_append(issues,'MISSING function gen_random_uuid() expected UUID generator callable by legacy and Phase 2 table defaults');
  else
    if pg_get_function_result(v_uuid_fn)<>'uuid' then issues:=array_append(issues,'MISMATCH gen_random_uuid() expected return type uuid'); end if;
    if exists(select 1 from pg_roles where rolname='authenticated') then
      if not has_function_privilege('authenticated',v_uuid_fn,'EXECUTE') then issues:=array_append(issues,'MISSING EXECUTE for authenticated on gen_random_uuid()'); end if;
    end if;
  end if;
  for item in select * from (values ('jobs','id'),('applications','id')) e(t,c) loop
    select pg_get_expr(d.adbin,d.adrelid) into v_default
    from pg_attribute a join pg_class c on c.oid=a.attrelid
    join pg_namespace n on n.oid=c.relnamespace
    left join pg_attrdef d on d.adrelid=a.attrelid and d.adnum=a.attnum
    where n.nspname='public' and c.relname=item.t and a.attname=item.c;
    if v_default is null or regexp_replace(lower(v_default),'[[:space:]]','','g')<>'gen_random_uuid()' then
      issues:=array_append(issues,format('MISMATCH default public.%I.%I expected gen_random_uuid(); actual=%s',item.t,item.c,coalesce(v_default,'<missing>')));
    end if;
  end loop;

  for item in select * from (values
    ('jobs_recruiter_status_created_idx','recruiter_id, status, created_at DESC'),
    ('jobs_open_created_idx','created_at DESC'),
    ('applications_candidate_created_idx','candidate_id, created_at DESC'),
    ('applications_job_status_idx','job_id, status')
  ) e(name,definition_fragment) loop
    if to_regclass('public.'||item.name) is null then issues:=array_append(issues,'MISSING required index public.'||item.name||' expected '||item.definition_fragment);
    elsif not exists(select 1 from pg_indexes i where i.schemaname='public' and i.indexname=item.name and lower(i.indexdef) like '%'||lower(item.definition_fragment)||'%') then issues:=array_append(issues,'MISMATCH index public.'||item.name||' expected '||item.definition_fragment); end if;
  end loop;
  if not exists(select 1 from pg_indexes where schemaname='public' and indexname='jobs_open_created_idx' and indexdef ilike '%where (status = ''open''%') then issues:=array_append(issues,'MISMATCH index jobs_open_created_idx expected partial predicate status=open'); end if;
  for item in select * from (values ('profiles'),('jobs'),('applications')) e(t) loop
    if not exists(select 1 from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relname=item.t and c.relrowsecurity and not c.relforcerowsecurity) then issues:=array_append(issues,'MISSING/MISMATCH RLS on public.'||item.t||' expected enabled=true, forced=false'); end if;
  end loop;

  for item in select * from (values
    ('profiles_select_self_or_recruiter_applicant','profiles','SELECT','authenticated','auth.uid'),('profiles_select_self_or_recruiter_applicant','profiles','SELECT','authenticated','private.is_recruiter'),
    ('profiles_update_self','profiles','UPDATE','authenticated','auth.uid'),
    ('jobs_public_open','jobs','SELECT','anon','status'),('jobs_public_open','jobs','SELECT','anon','open'),
    ('jobs_open_or_recruiter_owned','jobs','SELECT','authenticated','status'),('jobs_open_or_recruiter_owned','jobs','SELECT','authenticated','private.is_recruiter'),('jobs_open_or_recruiter_owned','jobs','SELECT','authenticated','private.is_candidate'),('jobs_open_or_recruiter_owned','jobs','SELECT','authenticated','private.has_applied_to_job'),
    ('jobs_recruiter_insert_own','jobs','INSERT','authenticated','private.is_recruiter'),('jobs_recruiter_insert_own','jobs','INSERT','authenticated','auth.uid'),
    ('jobs_recruiter_update_own','jobs','UPDATE','authenticated','private.is_recruiter'),('jobs_recruiter_update_own','jobs','UPDATE','authenticated','auth.uid'),
    ('jobs_recruiter_delete_own','jobs','DELETE','authenticated','private.is_recruiter'),('jobs_recruiter_delete_own','jobs','DELETE','authenticated','auth.uid'),
    ('applications_candidate_or_job_recruiter_read','applications','SELECT','authenticated','auth.uid'),('applications_candidate_or_job_recruiter_read','applications','SELECT','authenticated','private.is_recruiter'),
    ('applications_candidate_apply_to_open_job','applications','INSERT','authenticated','private.is_candidate'),('applications_candidate_apply_to_open_job','applications','INSERT','authenticated','auth.uid'),('applications_candidate_apply_to_open_job','applications','INSERT','authenticated','open'),
    ('applications_candidate_withdraw','applications','DELETE','authenticated','private.is_candidate'),('applications_candidate_withdraw','applications','DELETE','authenticated','auth.uid'),('applications_candidate_withdraw','applications','DELETE','authenticated','pending'),('applications_candidate_withdraw','applications','DELETE','authenticated','shortlisted'),
    ('applications_recruiter_update_own_job','applications','UPDATE','authenticated','private.is_recruiter'),('applications_recruiter_update_own_job','applications','UPDATE','authenticated','auth.uid')
  ) e(p,t,cmd,role_name,fragment) loop
    if not exists(select 1 from pg_policies q where q.schemaname='public' and q.tablename=item.t and q.policyname=item.p and q.cmd=item.cmd and q.permissive='PERMISSIVE' and q.roles::text[]=array[item.role_name] and position(item.fragment in lower(coalesce(q.qual,'')||' '||coalesce(q.with_check,'')))>0) then issues:=array_append(issues,'MISSING/MISMATCH policy public.'||item.t||'.'||item.p||' expected permissive command='||item.cmd||', role='||item.role_name||', expression includes '||item.fragment); end if;
  end loop;

  for item in select * from (values
    ('profiles_set_updated_at','profiles','private','set_updated_at',19),('jobs_set_updated_at','jobs','private','set_updated_at',19),('applications_set_updated_at','applications','private','set_updated_at',19),('applications_normalize_insert','applications','private','normalize_application_insert',7),('on_auth_user_created','users','private','handle_new_user',5)
  ) e(t,rel,fs,fn,bits) loop
    if not exists(select 1 from pg_trigger tr join pg_class c on c.oid=tr.tgrelid join pg_namespace n on n.oid=c.relnamespace join pg_proc f on f.oid=tr.tgfoid join pg_namespace fn on fn.oid=f.pronamespace where not tr.tgisinternal and c.relname=item.rel and ((item.rel='users' and n.nspname='auth') or (item.rel<>'users' and n.nspname='public')) and tr.tgname=item.t and fn.nspname=item.fs and f.proname=item.fn and tr.tgtype=item.bits) then issues:=array_append(issues,'MISSING/MISMATCH trigger '||item.t||' expected event bits='||item.bits||' and handler '||item.fs||'.'||item.fn); end if;
  end loop;

  for item in select * from (values
    ('private','set_updated_at','','trigger','plpgsql',false,'v'),('private','handle_new_user','','trigger','plpgsql',true,'v'),('private','is_recruiter','','boolean','sql',true,'s'),('private','is_candidate','','boolean','sql',true,'s'),('private','has_applied_to_job','uuid','boolean','sql',true,'s'),('private','normalize_application_insert','','trigger','plpgsql',true,'v'),('auth','uid','','uuid','sql',false,'s')
  ) e(schema_name,fn,args,result_type,lang,definer,volatility) loop
    oid_value := null;
    select p.oid,pg_get_userbyid(p.proowner) into oid_value,owner_name
    from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname=item.schema_name and p.proname=item.fn and oidvectortypes(p.proargtypes)=item.args
    limit 1;
    if oid_value is null then issues:=array_append(issues,'MISSING function '||item.schema_name||'.'||item.fn||'('||item.args||')'); continue; end if;
    if (select pg_get_function_result(oid_value))<>item.result_type then issues:=array_append(issues,'MISMATCH return type for '||item.schema_name||'.'||item.fn||' expected '||item.result_type); end if;
    if (select l.lanname from pg_proc p join pg_language l on l.oid=p.prolang where p.oid=oid_value)<>item.lang then issues:=array_append(issues,'MISMATCH language for '||item.schema_name||'.'||item.fn||' expected '||item.lang); end if;
    if (select prosecdef from pg_proc where oid=oid_value)<>item.definer then issues:=array_append(issues,'MISMATCH SECURITY DEFINER setting for '||item.schema_name||'.'||item.fn); end if;
    if (select provolatile from pg_proc where oid=oid_value)<>item.volatility then issues:=array_append(issues,'MISMATCH volatility for '||item.schema_name||'.'||item.fn||' expected '||item.volatility); end if;
    if item.schema_name='private' and (select proconfig from pg_proc where oid=oid_value) is distinct from array['search_path=""']::text[] then issues:=array_append(issues,'MISMATCH search_path for '||item.schema_name||'.'||item.fn||' expected empty fixed search_path'); end if;
    if owner_name in ('anon','authenticated') then issues:=array_append(issues,'UNSAFE owner for '||item.schema_name||'.'||item.fn||': '||owner_name); end if;
    if item.schema_name='private' and item.fn not in ('set_updated_at','handle_new_user','normalize_application_insert') and exists(select 1 from pg_roles where rolname='authenticated') then
      if not has_function_privilege('authenticated',oid_value,'EXECUTE') then issues:=array_append(issues,'MISSING EXECUTE for authenticated on '||item.schema_name||'.'||item.fn); end if;
    end if;
    if item.schema_name='private' and exists(select 1 from pg_roles where rolname='anon') then
      if has_function_privilege('anon',oid_value,'EXECUTE') then issues:=array_append(issues,'UNEXPECTED EXECUTE for anon on '||item.schema_name||'.'||item.fn); end if;
    end if;
    if item.schema_name='private' and exists(select 1 from pg_proc p cross join lateral aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a where p.oid=oid_value and a.grantee=0 and a.privilege_type='EXECUTE') then issues:=array_append(issues,'UNEXPECTED EXECUTE for PUBLIC on '||item.schema_name||'.'||item.fn); end if;
  end loop;

  if exists(select 1 from pg_roles where rolname='authenticated') and exists(select 1 from pg_namespace where nspname='private') then
    if not has_schema_privilege('authenticated','private','USAGE') then issues:=array_append(issues,'MISSING schema USAGE on private for authenticated'); end if;
  end if;
  if exists(select 1 from pg_namespace where nspname='private') then
    if exists(select 1 from pg_roles where rolname='anon') then
      if has_schema_privilege('anon','private','USAGE') then issues:=array_append(issues,'UNEXPECTED private schema USAGE for anon'); end if;
    end if;
    if exists(select 1 from pg_namespace n cross join lateral aclexplode(coalesce(n.nspacl,acldefault('n',n.nspowner))) a where n.nspname='private' and a.grantee=0 and a.privilege_type='USAGE') then issues:=array_append(issues,'UNEXPECTED private schema USAGE for PUBLIC'); end if;
  end if;
  if to_regclass('public.profiles') is not null and exists(select 1 from pg_roles where rolname='authenticated') then
    if not has_table_privilege('authenticated','public.profiles','SELECT') or not has_column_privilege('authenticated','public.profiles','full_name','UPDATE') then issues:=array_append(issues,'MISSING legacy profiles SELECT or full_name UPDATE privilege'); end if;
  end if;
  if to_regclass('public.jobs') is not null then
    if exists(select 1 from pg_roles where rolname in ('anon','authenticated') group by 1 having count(*)=2) then
      if not has_table_privilege('anon','public.jobs','SELECT') or not has_table_privilege('authenticated','public.jobs','INSERT') or not has_table_privilege('authenticated','public.jobs','UPDATE') or not has_table_privilege('authenticated','public.jobs','DELETE') then issues:=array_append(issues,'MISSING legacy jobs SELECT/INSERT/UPDATE/DELETE privileges'); end if;
    end if;
  end if;
  if to_regclass('public.applications') is not null and exists(select 1 from pg_roles where rolname='authenticated') then
    if not has_table_privilege('authenticated','public.applications','SELECT') or not has_column_privilege('authenticated','public.applications','job_id','INSERT') or not has_column_privilege('authenticated','public.applications','candidate_id','INSERT') or not has_column_privilege('authenticated','public.applications','cover_letter','INSERT') or not has_column_privilege('authenticated','public.applications','status','UPDATE') or not has_table_privilege('authenticated','public.applications','DELETE') then issues:=array_append(issues,'MISSING completion applications SELECT, allowed-column INSERT, status UPDATE, or legacy DELETE privileges'); end if;
  end if;
  if to_regprocedure('private.set_updated_at()') is not null and to_regprocedure('private.handle_new_user()') is not null and exists(select 1 from pg_roles where rolname='authenticated') then
    if has_function_privilege('authenticated','private.set_updated_at()','EXECUTE') or has_function_privilege('authenticated','private.handle_new_user()','EXECUTE') then issues:=array_append(issues,'UNEXPECTED direct authenticated EXECUTE on trigger-only helper'); end if;
  end if;

  if cardinality(issues)>0 then
    foreach v_issue in array issues loop raise notice 'BASELINE FAIL: %',v_issue; end loop;
    raise exception 'RecruitFlow legacy baseline FAIL: % mandatory prerequisite(s) missing or mismatched. See BASELINE FAIL notices.',cardinality(issues);
  end if;
end;
$baseline_gate$;

-- Manual prerequisites: exact text equivalence for complete definitions whose
-- PostgreSQL deparser output cannot safely be predicted without running this
-- against the target PostgreSQL version. These MUST remain false until an
-- operator compares the catalog output above with the cited source definition.
-- Change only a temporary local review copy after comparison. This block makes
-- an unreviewed script fail closed instead of turning printed definitions into
-- an automatic pass. The listed object keys are the complete legacy inventory.
do $manual_definition_gate$
declare item record; pending integer:=0;
begin
  for item in select * from (values
    ('columns/defaults: public.profiles','202610120001_recruitflow.sql: profiles table DDL',false),
    ('columns/defaults: public.jobs','202610120001_recruitflow.sql: jobs table DDL',false),
    ('columns/defaults: public.applications','202610120001_recruitflow.sql: applications table DDL plus 202611290002 completion DDL',false),
    ('constraints: profiles_pkey, profiles_id_fkey, profiles_email_key, profiles_role_check','202610120001_recruitflow.sql: profiles DDL',false),
    ('constraints: jobs_pkey, jobs_recruiter_id_fkey, jobs_title_check, jobs_department_check, jobs_location_check, jobs_employment_type_check, jobs_status_check','202610120001_recruitflow.sql: jobs DDL',false),
    ('constraints: applications_pkey, applications_job_id_fkey, applications_candidate_id_fkey, applications_one_per_candidate_per_job, applications_status_check','both legacy migration files',false),
    ('indexes: jobs_recruiter_status_created_idx, jobs_open_created_idx, applications_candidate_created_idx, applications_job_status_idx','202610120001_recruitflow.sql: index DDL',false),
    ('policies: all 11 legacy policies on profiles, jobs, applications','both legacy migration files: complete USING/WITH CHECK expressions',false),
    ('functions: private.set_updated_at, private.handle_new_user, private.is_recruiter, private.is_candidate, private.has_applied_to_job, private.normalize_application_insert','both legacy migration files: complete function bodies and attributes',false),
    ('triggers: three timestamp triggers, applications_normalize_insert, on_auth_user_created','both legacy migration files: complete trigger event definitions and handlers',false),
    ('ACLs/owners: schemas, core tables, columns, legacy helpers and Auth dependencies','both legacy migration files plus Supabase Auth baseline',false),
    ('Auth dependencies: auth.users shape, auth.uid() definition/privileges and signup trigger compatibility','Supabase-provided Auth implementation; version/environment specific',false)
  ) e(object_key,expected_source,operator_verified) loop
    if not item.operator_verified then
      pending:=pending+1;
      raise notice 'BASELINE FAIL: manual exact-definition verification required for %; expected source: %',item.object_key,item.expected_source;
    end if;
  end loop;
  if pending>0 then
    raise exception 'BASELINE FAIL: % mandatory exact-definition manual prerequisite(s) remain unverified.',pending;
  end if;
  raise notice 'BASELINE PASS: every automated prerequisite matched and every manual exact-definition prerequisite was verified.';
end;
$manual_definition_gate$;

commit;
