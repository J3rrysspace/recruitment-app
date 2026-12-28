import { useCallback, useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { useRecruitFlowData } from '../data/useRecruitFlowData'
import { supabase, supabaseConfigured } from '../lib/supabaseClient'
import ConfirmDialog from '../components/ConfirmDialog'

import { updatePageMetadata } from '../lib/pageMetadata'

function AdminDashboard() {
  useEffect(() => {
    updatePageMetadata({ title: 'Admin Dashboard | RecruitFlow', description: 'RecruitFlow administrative workspace.', canonicalPath: '/admin', robots: 'noindex, nofollow' })
  }, [])
  const { jobs, loading, error, refresh } = useRecruitFlowData()
  const [requests, setRequests] = useState([])
  const [auditEntries, setAuditEntries] = useState([])
  const [adminLoading, setAdminLoading] = useState(true)
  const [adminError, setAdminError] = useState('')
  const [busyRequestId, setBusyRequestId] = useState('')
  const [selectedCandidate, setSelectedCandidate] = useState(null)
  const [candidateApplications, setCandidateApplications] = useState([])
  const [actionMessage, setActionMessage] = useState('')
  const [pendingAccountChange, setPendingAccountChange] = useState(null)
  const [statusBusy, setStatusBusy] = useState(false)
  const openJobs = jobs.filter((job) => job.status === 'Open').length

  const refreshAdminData = useCallback(async () => {
    if (!supabaseConfigured) {
      setAdminError('Supabase is not configured.')
      setAdminLoading(false)
      return
    }
    setAdminLoading(true)
    setAdminError('')
    try {
      const [requestResult, auditResult] = await Promise.all([
        supabase.from('recruiter_requests')
          .select('id, user_id, status, requested_at, reviewed_at, decision_note')
          .order('requested_at', { ascending: false }),
        supabase.from('admin_audit_log')
          .select('id, actor_user_id, target_user_id, action, entity_type, entity_id, details, created_at')
          .order('created_at', { ascending: false })
          .limit(20),
      ])
      const errors = [requestResult.error, auditResult.error].filter(Boolean)
      if (errors.length) {
        setAdminError(errors.map((item) => item.message).join(' '))
      } else {
        setRequests(requestResult.data || [])
        setAuditEntries(auditResult.data || [])
      }
    } catch (requestError) {
      setAdminError(requestError.message || 'Admin data could not be loaded.')
    } finally {
      setAdminLoading(false)
    }
  }, [])

  useEffect(() => {
    let active = true
    Promise.resolve().then(() => { if (active) refreshAdminData() })
    return () => { active = false }
  }, [refreshAdminData])

  async function reviewRequest(request, decision) {
    setBusyRequestId(request.id)
    setActionMessage('')
    const { error: reviewError } = await supabase.rpc('review_recruiter_request', {
      p_request_id: request.id,
      p_decision: decision,
      p_note: null,
    })
    if (reviewError) setActionMessage(reviewError.message || 'Could not review this request.')
    else setActionMessage(`Recruiter request ${decision}.`)
    setBusyRequestId('')
    await refreshAdminData()
  }

  async function inspectCandidate(userId) {
    setActionMessage('')
    setCandidateApplications([])
    try {
      const [{ data: profileRows, error: profileError }, { data: applicationRows, error: applicationError }] = await Promise.all([
        supabase.rpc('admin_list_candidate_profile', { p_candidate_id: userId }),
        supabase.rpc('admin_list_candidate_applications', { p_candidate_id: userId, p_limit: 50, p_offset: 0 }),
      ])
      if (profileError || applicationError) {
        setActionMessage(profileError?.message || applicationError?.message || 'Could not load candidate details.')
        setSelectedCandidate(null)
        return
      }
      setSelectedCandidate(profileRows?.[0] || null)
      setCandidateApplications(applicationRows || [])
    } catch (requestError) {
      setActionMessage(requestError.message || 'Could not load candidate details.')
      setSelectedCandidate(null)
    }
  }

  async function changeAccountStatus(userId, status) {
    setActionMessage('')
    setStatusBusy(true)
    try {
      const { error: statusError } = await supabase.rpc('admin_set_account_status', {
        p_user_id: userId,
        p_status: status,
        p_reason_code: status === 'suspended' ? 'other' : null,
      })
      if (statusError) setActionMessage(statusError.message || 'Could not update account status.')
      else {
        setActionMessage(`Account ${status}.`)
        await inspectCandidate(userId)
        await refreshAdminData()
      }
    } catch (requestError) {
      setActionMessage(requestError.message || 'Could not update account status.')
    } finally {
      setStatusBusy(false)
      setPendingAccountChange(null)
    }
  }

  return (
    <main className="candidate-main admin-dashboard">
      <header className="candidate-header">
        <div>
          <p className="dashboard-eyebrow">ADMIN WORKSPACE</p>
          <h1>Platform overview</h1>
          <p>Review platform activity and approved recruiter operations.</p>
        </div>
        <Link className="new-job-button" to="/recruiter">Recruiter workspace</Link>
      </header>

      {error && (
        <p className="application-feedback error" role="alert">
          {error} <button type="button" onClick={refresh}>Retry</button>
        </p>
      )}

      {loading ? (
        <p role="status">Loading platform overview…</p>
      ) : (
        <section className="candidate-stats" aria-label="Platform statistics">
          <article className="stat-card"><span>Total jobs</span><strong>{jobs.length}</strong><small>Across all statuses</small></article>
          <article className="stat-card"><span>Open jobs</span><strong>{openJobs}</strong><small>Accepting applications</small></article>
        </section>
      )}

      {adminError && <p className="application-feedback error" role="alert">Admin data is unavailable: {adminError} <button type="button" onClick={refreshAdminData}>Retry</button></p>}
      {actionMessage && <p className="application-feedback" role="status">{actionMessage}</p>}

      <section className="candidate-panel">
        <div className="candidate-panel-heading">
          <div>
            <h2>Recruiter access requests</h2>
            <p>Approvals and rejections are checked and recorded by authorized database functions.</p>
          </div>
        </div>
        {adminLoading ? <p role="status">Loading access requests…</p> : requests.length ? (
          <div className="applications-table">
            <div className="table-header"><span>Account ID</span><span>Requested</span><span>Status</span><span>Review</span></div>
            {requests.map((request) => (
              <div className="application-row" key={request.id}>
                <span>{request.user_id}</span>
                <span>{new Date(request.requested_at).toLocaleDateString()}</span>
                <span>{request.status}</span>
                <span className="jobs-actions">
                  <button type="button" onClick={() => inspectCandidate(request.user_id)}>Review account</button>
                  {request.status === 'pending' && <>
                    <button type="button" onClick={() => reviewRequest(request, 'approved')} disabled={Boolean(busyRequestId)}>{busyRequestId === request.id ? 'Saving…' : 'Approve'}</button>
                    <button type="button" onClick={() => reviewRequest(request, 'rejected')} disabled={Boolean(busyRequestId)}>Reject</button>
                  </>}
                </span>
              </div>
            ))}
          </div>
        ) : <p className="candidate-empty">There are no recruiter access requests.</p>}
      </section>

      {selectedCandidate && <section className="candidate-panel" aria-labelledby="admin-candidate-title">
        <div className="candidate-panel-heading">
          <div><h2 id="admin-candidate-title">Candidate account</h2><p>{selectedCandidate.full_name || 'Unnamed account'} · {selectedCandidate.id}</p></div>
          <span className={`candidate-status ${selectedCandidate.account_status}`}>{selectedCandidate.account_status}</span>
        </div>
        <p>Roles: {(selectedCandidate.role_memberships || []).join(', ') || 'None'}</p>
        {selectedCandidate.id && selectedCandidate.account_status === 'active' && <button type="button" className="cancel-button" onClick={() => setPendingAccountChange({ userId: selectedCandidate.id, status: 'suspended' })}>Suspend account</button>}
        {selectedCandidate.id && selectedCandidate.account_status === 'suspended' && <button type="button" className="new-job-button" onClick={() => setPendingAccountChange({ userId: selectedCandidate.id, status: 'active' })}>Reactivate account</button>}
        <h3>Recent applications</h3>
        {candidateApplications.length ? <ul>{candidateApplications.map((application) => <li key={application.id}>{application.status} · job {application.job_id} · {new Date(application.applied_at).toLocaleDateString()}</li>)}</ul> : <p>No applications were returned for this candidate.</p>}
      </section>}

      <ConfirmDialog
        open={Boolean(pendingAccountChange)}
        title={pendingAccountChange?.status === 'suspended' ? 'Suspend this account?' : 'Reactivate this account?'}
        description={pendingAccountChange?.status === 'suspended'
          ? 'This account will lose access to RecruitFlow until an administrator reactivates it.'
          : 'This account will be able to access RecruitFlow again.'}
        confirmLabel={pendingAccountChange?.status === 'suspended' ? 'Suspend account' : 'Reactivate account'}
        busy={statusBusy}
        onCancel={() => setPendingAccountChange(null)}
        onConfirm={() => changeAccountStatus(pendingAccountChange.userId, pendingAccountChange.status)}
      />

      <section className="candidate-panel">
        <div className="candidate-panel-heading"><div><h2>Recent administrative activity</h2><p>Audit records are read from the protected database log.</p></div></div>
        {adminLoading ? <p role="status">Loading audit records…</p> : auditEntries.length ? <div className="applications-table">
          <div className="table-header"><span>Action</span><span>Target</span><span>Date</span><span>Details</span></div>
          {auditEntries.map((entry) => <div className="application-row" key={entry.id}>
            <span>{entry.action}</span><span>{entry.target_user_id || 'System'}</span><span>{new Date(entry.created_at).toLocaleString()}</span><span>{entry.entity_type}</span>
          </div>)}
        </div> : <p className="candidate-empty">No administrative activity has been recorded.</p>}
      </section>
    </main>
  )
}

export default AdminDashboard
