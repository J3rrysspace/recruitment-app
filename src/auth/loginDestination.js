export function safeReturnPath(pathname) {
  if (typeof pathname !== 'string' || !pathname.startsWith('/') || pathname.startsWith('//') || pathname.includes('\\')) {
    return null
  }
  if (['\0', '\n', '\r', '\t'].some((character) => pathname.includes(character))) return null
  return pathname
}

export function destinationForMemberships(memberships) {
  if (memberships.includes('admin')) return '/admin'
  if (memberships.includes('recruiter')) return '/recruiter'
  if (memberships.includes('candidate')) return '/candidate'
  return null
}