/// Typewriter effect that keeps the text's final layout.
///
/// `prepareTypewriter` splits every text node into a visible `.typed` span and a hidden
/// `.untyped` span holding the rest. The hidden text still takes up space, so lines never
/// reflow while typing. `typeOut` then moves characters from hidden to visible each frame.
/// Bold runs (`<strong>`) keep working because each text node is handled in place.

interface TypedPart {
  typed: HTMLSpanElement
  rest: HTMLSpanElement
}

const prepared = new WeakMap<HTMLElement, TypedPart[]>()

export function prepareTypewriter(element: HTMLElement) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return

  const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT)
  const nodes: Text[] = []
  while (walker.nextNode()) nodes.push(walker.currentNode as Text)

  const parts = nodes.map((node) => {
    const typed = document.createElement('span')
    typed.className = 'typed'
    const rest = document.createElement('span')
    rest.className = 'untyped'
    rest.textContent = node.data
    node.replaceWith(typed, rest)
    return { typed, rest }
  })
  prepared.set(element, parts)
}

/// Types the element out at `charactersPerFrame`. Resolves right away for elements
/// that were never prepared (for example when Reduce Motion is on).
export function typeOut(element: HTMLElement, charactersPerFrame = 3): Promise<void> {
  const parts = prepared.get(element)
  if (!parts) return Promise.resolve()
  prepared.delete(element)

  return new Promise((resolve) => {
    let index = 0
    const step = () => {
      let budget = charactersPerFrame
      while (budget > 0 && index < parts.length) {
        const { typed, rest } = parts[index]
        const remaining = rest.textContent ?? ''
        const chunk = remaining.slice(0, budget)
        typed.textContent += chunk
        rest.textContent = remaining.slice(chunk.length)
        budget -= chunk.length
        typed.classList.add('caret')
        if (rest.textContent === '') {
          if (index < parts.length - 1) typed.classList.remove('caret')
          index++
        }
      }
      if (index < parts.length) {
        requestAnimationFrame(step)
      } else {
        parts.at(-1)?.typed.classList.remove('caret')
        resolve()
      }
    }
    requestAnimationFrame(step)
  })
}
