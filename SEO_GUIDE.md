# RecruitFlow SEO and indexing guide

Updated: 2026-12-27

## Current implementation

- The canonical public origin is `https://silver-llama-a7f816.netlify.app`.
- The home and careers pages set page-specific titles, descriptions, canonical
  URLs, and Open Graph title/description/URL metadata in the browser.
- Public open-job detail pages set a title, short description, and canonical
  URL. Closed or missing jobs are marked `noindex`.
- Login, signup, recovery, dashboards, recruiter job management, and unknown
  routes are marked `noindex`.
- `public/robots.txt` points to `public/sitemap.xml`. The static sitemap lists
  the home and careers routes.
- `public/_redirects` rewrites registered React routes explicitly. It does not
  use a global `/*` rule, so crawler files are not routed to `index.html`.
- No JobPosting structured data is emitted because the repository has no
  verified employer organization details to put in that data.

This is a Vite single-page app. Route metadata is updated client-side, which
does not guarantee that every crawler or social preview bot will render it.
Dynamic job URLs are not listed in the static sitemap. Validate crawler output
and consider a verified server-side sitemap/prerender approach only if the
platform can provide it without inventing employer information.

The previous deployed responses for `/robots.txt` and `/sitemap.xml` were the
SPA HTML shell. The cause was the global `/* /index.html 200` rewrite, which
matched crawler requests. The local route list now has only registered React
paths. After a clean build, preview served the actual crawler files (`text/plain`
and `text/xml`); the XML parsed, contained two unique canonical URLs for `/`
and `/careers`, and contained no localhost or staging URLs. Netlify has not
been deployed from this workspace, so live crawler responses still require
verification after an approved deployment.

## Search Console setup

1. Create or select the authorized Google Search Console property for the
   deployed domain. Use the verification method available to the domain owner.
2. Verify the exact deployed canonical origin and redirect behavior before
   submitting anything.
3. Open the Sitemaps report and submit `https://silver-llama-a7f816.netlify.app/sitemap.xml`.
4. Use URL Inspection for `/` and `/careers`, then inspect actual rendered HTML
   and canonical values.
5. Review indexing, crawl, and sitemap errors after Google processes the
   property. A sitemap file does not prove Google has indexed the site.
6. If a custom production domain is approved, update the canonical origin,
   sitemap, robots sitemap URL, and deployment guide together, then verify the
   deployed response.

Do not add structured data or organization claims until actual employer and
business details are supplied and verified.
