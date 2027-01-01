import { describe, expect, it } from 'vitest'
import { canRecruiterTransition } from './applicationTransitions'

describe('applicationTransitions', () => {
  it('allows submitted applications to enter review or be rejected', () => {
    expect(canRecruiterTransition('Submitted', 'Under review')).toBe(true)
    expect(canRecruiterTransition('Submitted', 'Rejected')).toBe(true)
  })

  it('allows review to advance to interview and interview to reach an offer', () => {
    expect(canRecruiterTransition('Under review', 'Interview')).toBe(true)
    expect(canRecruiterTransition('Interview', 'Offer')).toBe(true)
    expect(canRecruiterTransition('Under review', 'Rejected')).toBe(true)
    expect(canRecruiterTransition('Interview', 'Rejected')).toBe(true)
  })

  it('blocks terminal and backwards transitions', () => {
    expect(canRecruiterTransition('Rejected', 'Submitted')).toBe(false)
    expect(canRecruiterTransition('Offer', 'Rejected')).toBe(false)
    expect(canRecruiterTransition('Submitted', 'Offer')).toBe(false)
  })
})
