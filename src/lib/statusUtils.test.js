import { describe, expect, it } from 'vitest'
import { APPLICATION_STATUSES, normalizeApplicationStatus, toDatabaseApplicationStatus } from './statusUtils'

describe('normalizeApplicationStatus', () => {
  it('preserves the database application statuses for display', () => {
    expect(normalizeApplicationStatus('submitted')).toBe('Submitted')
    expect(normalizeApplicationStatus('under_review')).toBe('Under review')
    expect(normalizeApplicationStatus('interview')).toBe('Interview')
    expect(normalizeApplicationStatus('offer')).toBe('Offer')
    expect(normalizeApplicationStatus('rejected')).toBe('Rejected')
  })

  it('uses only statuses supported by the database', () => {
    expect(APPLICATION_STATUSES).toEqual(['Submitted', 'Under review', 'Interview', 'Offer', 'Rejected'])
    expect(toDatabaseApplicationStatus('Under review')).toBe('under_review')
    expect(toDatabaseApplicationStatus('Unknown')).toBeNull()
  })

  it('does not disguise unsupported values as a valid status', () => {
    expect(normalizeApplicationStatus('pending')).toBe('Unknown')
    expect(normalizeApplicationStatus('unknown')).toBe('Unknown')
  })
})
