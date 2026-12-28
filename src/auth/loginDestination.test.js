import { describe, expect, it } from 'vitest'
import { destinationForMemberships, safeReturnPath } from './loginDestination'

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

  it('uses the highest available membership for the default destination', () => {
    expect(destinationForMemberships(['candidate', 'recruiter', 'admin'])).toBe('/admin')
    expect(destinationForMemberships(['candidate', 'recruiter'])).toBe('/recruiter')
    expect(destinationForMemberships(['candidate'])).toBe('/candidate')
    expect(destinationForMemberships([])).toBeNull()
  })
})
