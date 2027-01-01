import { Component } from 'react'

export default class AppErrorBoundary extends Component {
  state = { failed: false }

  static getDerivedStateFromError() {
    return { failed: true }
  }

  render() {
    if (this.state.failed) {
      return (
        <main className="route-message" role="alert">
          <section>
            <h1>RecruitFlow could not load this page.</h1>
            <p>Try reloading. If the problem continues, return later or contact support.</p>
            <button className="new-job-button" type="button" onClick={() => window.location.reload()}>
              Reload page
            </button>
          </section>
        </main>
      )
    }

    return this.props.children
  }
}
