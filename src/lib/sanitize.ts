import DOMPurify, { type Config } from 'dompurify'

/** The sanitised HTML as a fragment; empty when DOMPurify gives none back, never the source. */
export function sanitizeFragment(html: string, policy: Config): DocumentFragment {
  return DOMPurify.sanitize(html, { ...policy, RETURN_DOM_FRAGMENT: true }) ?? document.createDocumentFragment()
}
