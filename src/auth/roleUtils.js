export function hasRole(accountRole, requiredRole) {
  return (accountRole === 'candidate' || accountRole === 'recruiter')
    && accountRole === requiredRole
}
