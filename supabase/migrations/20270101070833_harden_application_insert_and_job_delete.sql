alter policy applications_candidate_apply_to_open_job
on public.applications
with check (
  (select private.is_candidate())
  and candidate_id = (select auth.uid())
  and status = 'submitted'
  and exists (
    select 1 from public.jobs j
    where j.id = applications.job_id and j.status = 'open'
  )
);

revoke delete on public.jobs from authenticated;
