const SITE_ORIGIN = 'https://silver-llama-a7f816.netlify.app'

function setMeta(selector, attribute, value) {
  let element = document.head.querySelector(selector)
  if (!element) {
    element = document.createElement('meta')
    const [key, keyValue] = selector.match(/\[(name|property)="([^"]+)"\]/).slice(1)
    element.setAttribute(key, keyValue)
    document.head.append(element)
  }
  element.setAttribute(attribute, value)
}

export function updatePageMetadata({ title, description, canonicalPath, robots = 'index, follow' }) {
  document.title = title
  setMeta('meta[name="description"]', 'content', description)
  setMeta('meta[name="robots"]', 'content', robots)
  setMeta('meta[property="og:title"]', 'content', title)
  setMeta('meta[property="og:description"]', 'content', description)
  setMeta('meta[property="og:type"]', 'content', 'website')
  setMeta('meta[name="twitter:card"]', 'content', 'summary')
  setMeta('meta[name="twitter:title"]', 'content', title)
  setMeta('meta[name="twitter:description"]', 'content', description)

  const canonicalUrl = new URL(canonicalPath, SITE_ORIGIN).toString()
  setMeta('meta[property="og:url"]', 'content', canonicalUrl)
  let canonical = document.head.querySelector('link[rel="canonical"]')
  if (!canonical) {
    canonical = document.createElement('link')
    canonical.rel = 'canonical'
    document.head.append(canonical)
  }
  canonical.href = canonicalUrl
}

export { SITE_ORIGIN }
