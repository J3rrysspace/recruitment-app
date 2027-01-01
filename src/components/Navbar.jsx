import { useState } from 'react'
import { Link, NavLink, useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/useAuth'

function Navbar() {
  const [menuOpen, setMenuOpen] = useState(false)
  const [signingOut, setSigningOut] = useState(false)
  const [signOutError, setSignOutError] = useState('')
  const { user, hasRole, signOut } = useAuth()
  const navigate = useNavigate()
  const dashboardPath = hasRole('recruiter') ? '/recruiter' : hasRole('candidate') ? '/candidate' : null

  async function handleSignOut() {
    setSigningOut(true)
    setSignOutError('')
    try {
      await signOut()
      setMenuOpen(false)
      navigate('/login', { replace: true })
    } catch {
      setSignOutError('You could not be logged out. Please try again.')
    } finally {
      setSigningOut(false)
    }
  }
  return (
    <nav className="navbar" aria-label="Primary navigation">
      <Link to="/" className="logo" onClick={() => setMenuOpen(false)}>RecruitFlow</Link>
      <button className="mobile-menu-button" type="button" aria-label="Toggle primary navigation" aria-expanded={menuOpen} aria-controls="primary-navigation" onClick={() => setMenuOpen((open) => !open)}>{menuOpen ? 'Close menu' : 'Open menu'}</button>
      <div id="primary-navigation" className={`nav-links ${menuOpen ? 'is-open' : ''}`}>
        <NavLink to="/" onClick={() => setMenuOpen(false)}>Home</NavLink><NavLink to="/careers" onClick={() => setMenuOpen(false)}>Find jobs</NavLink>
        {user ? <>{dashboardPath && <NavLink to={dashboardPath} onClick={() => setMenuOpen(false)}>Dashboard</NavLink>}<button type="button" onClick={handleSignOut} disabled={signingOut}>{signingOut ? 'Logging out…' : 'Log out'}</button></> : <><NavLink to="/login" onClick={() => setMenuOpen(false)}>Login</NavLink><NavLink to="/signup" onClick={() => setMenuOpen(false)}>Sign Up</NavLink></>}
      </div>
      {signOutError && <p className="application-feedback error nav-feedback" role="alert">{signOutError}</p>}
    </nav>
  )
}
export default Navbar
