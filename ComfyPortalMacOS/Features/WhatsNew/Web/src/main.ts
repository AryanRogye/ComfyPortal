import './index.css'
import { attachDotMatrixInteractions, renderDotMatrix, startDotMatrixMisfires } from './banner.ts'
import { parseRelease, splitHeadingEmoji, splitReleaseTitle, type Entry, type Release, type Section } from './release.ts'
import { prepareTypewriter, typeOut } from './typewriter.ts'

/// Swift <-> page bridge.
///
/// Page -> Swift: `window.webkit.messageHandlers.whatsNew.postMessage({ action: "ready", content: "" })`
/// once the page is listening.
///
/// Swift -> Page: dispatch a `loadRelease` event, `release` is the JSON string or object:
///   window.dispatchEvent(new CustomEvent('loadRelease', { detail: { release } }))
/// `window.loadRelease(release)` does the same thing for quick `evaluateJavaScript` calls.
declare global {
  interface Window {
    webkit?: {
      messageHandlers: {
        whatsNew?: { postMessage: (message: { action: string; content: string }) => void }
      }
    }
    loadRelease?: (release: unknown) => void
  }
}

const app = document.getElementById('app')!

/// Small DOM builder so every piece of release text goes through `textContent`, never `innerHTML`.
function el<K extends keyof HTMLElementTagNameMap>(
  tag: K,
  className?: string,
  children: (Node | string | null | undefined)[] = [],
): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag)
  if (className) node.className = className
  for (const child of children) {
    if (child != null) node.append(child)
  }
  return node
}

/// Zero padded counter used in the margins, e.g. 2 -> "0002".
function counter(value: number) {
  return String(value).padStart(4, '0')
}

// MARK: - Rendering

function renderRelease(release: Release) {
  const { product, version, tagline } = splitReleaseTitle(release.title)
  const entryCount = release.sections.reduce((count, section) => count + section.entries.length, 0)
  document.title = release.title

  /// Masthead: the version struck in dot-matrix, with the print job line under it.
  const matrix = renderDotMatrix(version ? `NEW ${version}` : 'NEW')
  const masthead = el('header', 'masthead print', [
    matrix,
    el('div', 'job-line', [
      el('span', undefined, [`${(product ?? 'ComfyPortal').toUpperCase()} / ${tagline.toUpperCase()}`]),
      el('span', undefined, [version ? `RELEASE ${version}` : 'RELEASE NOTES']),
    ]),
  ])

  const intro = release.intro
    ? el('div', 'row intro print', [
        el('span', 'gutter', ['->']),
        el('p', 'type', [release.intro]),
      ])
    : null

  const meta = el('div', 'row meta print', [
    el('span', 'gutter', ['*']),
    el('p', undefined, [
      `${counter(entryCount)} ${entryCount === 1 ? 'CHANGE' : 'CHANGES'}`,
      release.sections.length > 1 ? ` / ${counter(release.sections.length)} SECTIONS` : null,
    ]),
  ])

  let entryNumber = 0
  const sections = release.sections.map((section) => {
    const node = renderSection(section, entryNumber)
    entryNumber += section.entries.length
    return node
  })

  const end = el('footer', 'end print', [
    el('div', 'perforation'),
    el('p', 'end-title', ['*** END OF RELEASE NOTES ***']),
    el('p', 'end-meta', [
      `${counter(entryCount)} ITEMS PRINTED`,
      version ? ` / ${(product ?? 'COMFYPORTAL').toUpperCase()} ${version}` : null,
    ]),
  ])

  app.replaceChildren(masthead, ...(intro ? [intro] : []), meta, ...sections, end)
  app.classList.remove('is-empty')

  app.querySelectorAll<HTMLElement>('.type').forEach(prepareTypewriter)
  startDotMatrixMisfires(matrix)
  attachDotMatrixInteractions(matrix, masthead)
  printOnScroll()
}

function renderSection(section: Section, firstEntryNumber: number) {
  const heading = section.heading ? splitHeadingEmoji(section.heading) : null
  const header = heading
    ? el('div', 'row section-header print', [
        el('span', 'gutter', ['=>']),
        el('h2', undefined, [
          heading.text,
          heading.emoji ? el('span', 'emoji', [heading.emoji]) : null,
        ]),
      ])
    : null

  const entries = section.entries.map((entry, index) => renderEntry(entry, firstEntryNumber + index + 1))
  return el('section', 'section', [header, ...entries])
}

function renderEntry(entry: Entry, number: number) {
  const description = el(
    'p',
    'description type',
    entry.description.map((run) => (run.bold ? el('strong', undefined, [run.text]) : run.text)),
  )

  return el('article', 'row entry print', [
    el('span', 'gutter', [el('span', 'marker', ['*']), el('span', 'number', [counter(number)])]),
    el('div', 'entry-body', [el('h3', undefined, [entry.title]), description]),
  ])
}

function renderUnavailable() {
  app.replaceChildren(
    el('header', 'masthead', [renderDotMatrix('404')]),
    el('div', 'row intro', [
      el('span', 'gutter', ['->']),
      el('p', undefined, ['Release notes unavailable. Nothing came off the printer for this version.']),
    ]),
  )
  app.classList.remove('is-empty')
}

/// "Prints" elements as they scroll into view: each line feeds in, then its `.type`
/// text is typed out. Elements arriving together are staggered.
///
/// Swift may load the release while the WebView is still off screen. WebKit freezes
/// animations in a hidden document, so wait until the page is visible before starting,
/// otherwise the content would sit invisible and the effect would be missed.
function printOnScroll() {
  if (document.hidden) {
    document.addEventListener('visibilitychange', printOnScroll, { once: true })
    return
  }

  const targets = [...app.querySelectorAll<HTMLElement>('.print')]
  const print = (target: HTMLElement, delay: number) => {
    window.setTimeout(() => {
      target.classList.add('printed')
      target.querySelectorAll<HTMLElement>('.type').forEach((element) => void typeOut(element))
    }, delay)
  }

  if (!('IntersectionObserver' in window)) {
    targets.forEach((target) => print(target, 0))
    return
  }

  const observer = new IntersectionObserver(
    (records) => {
      records
        .filter((record) => record.isIntersecting)
        .forEach((record, index) => {
          print(record.target as HTMLElement, Math.min(index, 10) * 90)
          observer.unobserve(record.target)
        })
    },
    { threshold: 0.1 },
  )
  targets.forEach((target) => observer.observe(target))
}

// MARK: - Loading

function loadRelease(value: unknown) {
  const release = parseRelease(value)
  if (release) {
    renderRelease(release)
  } else {
    renderUnavailable()
  }
}

window.loadRelease = loadRelease
window.addEventListener('loadRelease', (event) => {
  loadRelease((event as CustomEvent<{ release: unknown }>).detail?.release)
})

if (window.webkit?.messageHandlers.whatsNew) {
  window.webkit.messageHandlers.whatsNew.postMessage({ action: 'ready', content: '' })
} else if (import.meta.env.DEV) {
  /// `npm run dev` previews the real configs. Pick one with `?version=1.12`, defaults to the newest.
  const configs = import.meta.glob('../../../../../WhatsNew/ReleaseNotes/*.json', { import: 'default' })
  const byVersion = new Map(
    Object.entries(configs).map(([path, load]) => [path.split('/').pop()!.replace(/\.json$/, ''), load]),
  )
  const versions = [...byVersion.keys()].sort((a, b) => a.localeCompare(b, undefined, { numeric: true }))
  const requested = new URLSearchParams(location.search).get('version') ?? versions.at(-1)
  const load = requested ? byVersion.get(requested) : undefined
  if (load) {
    load().then(loadRelease)
  } else {
    renderUnavailable()
  }
}
