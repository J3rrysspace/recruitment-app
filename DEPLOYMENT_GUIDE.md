# Deployment Guide

Updated: 2026-12-27

## Current repository settings

- Build command: `npm run build`
- Publish directory: `dist`
- Netlify route rewrites: `public/_redirects` explicitly lists the registered React routes; it has no global catch-all
- Vite environment directory: `src/`
- Required browser settings: `VITE_SUPABASE_URL`, `VITE_SUPABASE_PUBLISHABLE_KEY`
- Canonical public origin currently configured in page metadata: `https://silver-llama-a7f816.netlify.app`

## Release preparation

1. Configure the two publishable frontend variables in the hosting provider's build environment without sharing their values in logs.
2. Confirm the target Supabase schema and migration state. Do not infer this from the repository migration files.
3. Run local tests, lint, build, and dependency audit with registry access.
4. Set the deployed origin and recovery/confirmation redirect URLs in Supabase Auth only after review and explicit approval.
5. Confirm the intended Git branch and commit in Netlify.
6. Prepare a deployment summary and obtain explicit production deployment approval.
7. After approval, deploy and verify route loads, auth redirects, and smoke-test behavior.

## Current status

The public site was reachable by HTTP, and the previous live response returned the SPA HTML shell for `/robots.txt` and `/sitemap.xml`. The repository's `/* /index.html 200` rule was the cause: it matched both crawler paths and rewrote them to the app shell. The local fix removes the catch-all and lists the registered React routes explicitly. A production build now places `_redirects`, `robots.txt`, and `sitemap.xml` in `dist`; local preview returns the crawler files with `text/plain` and `text/xml` content types and their exact file contents. The fix has not been pushed or deployed, so live behavior remains unchanged. Netlify's connected branch, deploy logs, build settings, environment-variable names/settings, Supabase URL, and Auth redirects still require account access.

## Rollback

Use the hosting provider's prior successful deployment only after confirming its commit and compatibility with the current database. Database rollback must follow the reviewed migration-specific recovery procedure; do not reset the database or blindly reverse data migrations.
