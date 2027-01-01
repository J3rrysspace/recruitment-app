export const APPLICATION_STATUSES = ['Submitted', 'Under review', 'Interview', 'Offer', 'Rejected']

const STATUS_LABELS = new Map([
  ['submitted', 'Submitted'],
  ['under review', 'Under review'],
  ['interview', 'Interview'],
  ['offer', 'Offer'],
  ['rejected', 'Rejected'],
])

const STATUS_TRANSITIONS = {
  Submitted: ['Under review', 'Rejected'],
  'Under review': ['Interview', 'Rejected'],
  Interview: ['Offer', 'Rejected'],
}

export function normalizeApplicationStatus(status = '') {
  const value = status.toLowerCase().replaceAll('_', ' ').trim()
  return STATUS_LABELS.get(value) || 'Unknown'
}

export function toDatabaseApplicationStatus(status) {
  const label = normalizeApplicationStatus(status)
  return label === 'Unknown' ? null : label.toLowerCase().replaceAll(' ', '_')
}

export function canRecruiterTransition(currentStatus, nextStatus) {
  const current = normalizeApplicationStatus(currentStatus)
  const next = normalizeApplicationStatus(nextStatus)
  return STATUS_TRANSITIONS[current]?.includes(next) || false
}
