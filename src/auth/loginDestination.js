export function safeReturnPath(pathname) {
  if (typeof pathname !== 'string' || !pathname.startsWith('/') || pathname.startsWith('//') || pathname.includes('\\')) {
    return null
  }
  if (['\0', '\n', '\r', '\t'].some((character) => pathname.includes(character))) return null
  return pathname
}

export function destinationForRole(role) {
  if (role === 'recruiter') return '/recruiter'
  if (role === 'candidate') return '/candidate'
  return null
}