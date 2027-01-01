import { describe, expect, it } from 'vitest'
import { hasRole } from './roleUtils'

describe('roleUtils', () => {
  it('allows only the account profile role', () => {
    expect(hasRole('candidate', 'candidate')).toBe(true)
    expect(hasRole('candidate', 'recruiter')).toBe(false)
    expect(hasRole('recruiter', 'recruiter')).toBe(true)
    expect(hasRole('recruiter', 'candidate')).toBe(false)
  })

  it('does not grant app access to unsupported account roles', () => {
    expect(hasRole('admin', 'candidate')).toBe(false)
    expect(hasRole('admin', 'recruiter')).toBe(false)
    expect(hasRole('unknown', 'candidate')).toBe(false)
  })
})

