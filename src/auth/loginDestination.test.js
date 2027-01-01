import { describe, expect, it } from 'vitest'
import { destinationForRole, safeReturnPath } from './loginDestination'

describe('login destination', () => {
  it('accepts an internal requested route', () => {
    expect(safeReturnPath('/jobs?status=open')).toBe('/jobs?status=open')
  })

  it('rejects external and malformed requested routes', () => {
    expect(safeReturnPath('//example.com')).toBeNull()
    expect(safeReturnPath('https://example.com')).toBeNull()
    expect(safeReturnPath('/\\example.com')).toBeNull()
    expect(safeReturnPath('/jobs\n')).toBeNull()
  })

  it('routes only supported single-role accounts to their workspace', () => {
    expect(destinationForRole('recruiter')).toBe('/recruiter')
    expect(destinationForRole('candidate')).toBe('/candidate')
    expect(destinationForRole('admin')).toBeNull()
    expect(destinationForRole(null)).toBeNull()
  })
})
