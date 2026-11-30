/// Draws the masthead as a dot-matrix print: every pixel of the text is a round printer dot.
///
/// Each glyph is a 7 row bitmap, `#` is a struck dot, `.` is an unstruck dot position.
/// Unstruck positions still show as faint pin marks, which gives the grid its texture.
///
///   N       E
///   ●···●   ●●●●●
///   ●●··●   ●····
///   ...

const GLYPHS: Record<string, string[]> = {
  '0': ['.###.', '#...#', '#..##', '#.#.#', '##..#', '#...#', '.###.'],
  '1': ['..#..', '.##..', '..#..', '..#..', '..#..', '..#..', '.###.'],
  '2': ['.###.', '#...#', '....#', '..##.', '.#...', '#....', '#####'],
  '3': ['.###.', '#...#', '....#', '..##.', '....#', '#...#', '.###.'],
  '4': ['...#.', '..##.', '.#.#.', '#..#.', '#####', '...#.', '...#.'],
  '5': ['#####', '#....', '####.', '....#', '....#', '#...#', '.###.'],
  '6': ['..##.', '.#...', '#....', '####.', '#...#', '#...#', '.###.'],
  '7': ['#####', '....#', '...#.', '..#..', '.#...', '.#...', '.#...'],
  '8': ['.###.', '#...#', '#...#', '.###.', '#...#', '#...#', '.###.'],
  '9': ['.###.', '#...#', '#...#', '.####', '....#', '...#.', '.##..'],
  '.': ['..', '..', '..', '..', '..', '##', '##'],
  N: ['#...#', '##..#', '#.#.#', '#.#.#', '#..##', '#...#', '#...#'],
  E: ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
  W: ['#...#', '#...#', '#...#', '#.#.#', '#.#.#', '##.##', '#...#'],
  ' ': ['...', '...', '...', '...', '...', '...', '...'],
}

const GLYPH_ROWS = 7

/// Builds the dot grid for `text`, e.g. `renderDotMatrix("NEW 1.13")`.
/// Characters without a glyph are skipped. Each row gets `--row` so CSS can print it
/// top to bottom like a print head passing over the paper.
export function renderDotMatrix(text: string): HTMLDivElement {
  const glyphs = [...text.toUpperCase()].map((character) => GLYPHS[character]).filter(Boolean)
  const rows: string[] = []
  for (let row = 0; row < GLYPH_ROWS; row++) {
    rows.push(glyphs.map((glyph) => glyph[row]).join('.'))
  }

  const matrix = document.createElement('div')
  matrix.className = 'dot-matrix'
  matrix.setAttribute('role', 'img')
  matrix.setAttribute('aria-label', text)
  matrix.style.setProperty('--columns', String(rows[0]?.length ?? 0))

  rows.forEach((line, row) => {
    for (const cell of line) {
      const dot = document.createElement('span')
      dot.className = cell === '#' ? 'dot struck' : 'dot'
      dot.style.setProperty('--row', String(row))
      matrix.append(dot)
    }
  })
  return matrix
}

/// Every couple of seconds a few struck dots misfire for a moment, like a sticky print pin.
/// Does nothing when Reduce Motion is on, and skips ticks while the page is hidden.
export function startDotMatrixMisfires(matrix: HTMLElement) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return

  const struck = [...matrix.querySelectorAll<HTMLElement>('.struck')]
  if (struck.length === 0) return

  window.setInterval(() => {
    if (document.hidden) return
    const count = 2 + Math.floor(Math.random() * 4)
    for (let i = 0; i < count; i++) {
      const dot = struck[Math.floor(Math.random() * struck.length)]
      dot.classList.add('misfire')
      window.setTimeout(() => dot.classList.remove('misfire'), 120 + Math.random() * 160)
    }
  }, 1700 + Math.random() * 900)
}

/// Hover: the cursor works like a flashlight and a magnet over the print.
/// Faint pin marks near the cursor light up into full dots, and struck dots get nudged
/// away from it, springing back once the cursor moves on. CSS does the drawing from
/// three variables set per dot: `--heat` (0 to 1, how close the cursor is) and `--dx` / `--dy`
/// (how far to push the dot, in px).
///
/// Click: reprints the title, striking the rows in again from the top.
///
/// `area` is the element that listens for the pointer, so the effect starts a little
/// before the cursor reaches the dots themselves.
export function attachDotMatrixInteractions(matrix: HTMLElement, area: HTMLElement) {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return

  const dots = [...matrix.querySelectorAll<HTMLElement>('.dot')]
  let centers: { x: number; y: number }[] = []
  let pitch = 0
  let pointer: { x: number; y: number } | null = null
  let frame = 0

  /// Dot centers from layout (`offsetLeft` / `offsetTop`), which ignore the hover transforms.
  const measureDots = () => {
    centers = dots.map((dot) => ({
      x: dot.offsetLeft + dot.offsetWidth / 2,
      y: dot.offsetTop + dot.offsetHeight / 2,
    }))
    pitch = centers.length > 1 ? Math.abs(centers[1].x - centers[0].x) : 10
  }

  const updateDots = () => {
    frame = 0
    const radius = pitch * 6
    dots.forEach((dot, index) => {
      let heat = 0
      let dx = 0
      let dy = 0
      if (pointer) {
        const offsetX = centers[index].x - pointer.x
        const offsetY = centers[index].y - pointer.y
        const distance = Math.hypot(offsetX, offsetY)
        if (distance < radius) {
          /// Smoothstep falloff: full strength near the cursor, fading out softly at the edge.
          const closeness = 1 - distance / radius
          heat = closeness * closeness * (3 - 2 * closeness)
          const push = (heat * pitch * 0.75) / (distance || 1)
          dx = offsetX * push
          dy = offsetY * push
        }
      }
      /// Only touch dots that are, or just were, near the cursor.
      if (heat === 0 && dot.dataset.hot !== '1') return
      dot.dataset.hot = heat > 0 ? '1' : ''
      dot.style.setProperty('--heat', heat.toFixed(3))
      dot.style.setProperty('--dx', dx.toFixed(2))
      dot.style.setProperty('--dy', dy.toFixed(2))
    })
  }

  const scheduleUpdate = () => {
    if (!frame) frame = requestAnimationFrame(updateDots)
  }

  area.addEventListener('pointerenter', measureDots)
  area.addEventListener('pointermove', (event) => {
    if (centers.length === 0) measureDots()
    const rect = matrix.getBoundingClientRect()
    pointer = { x: event.clientX - rect.left, y: event.clientY - rect.top }
    scheduleUpdate()
  })
  area.addEventListener('pointerleave', () => {
    pointer = null
    scheduleUpdate()
  })
  window.addEventListener('resize', () => {
    centers = []
  })

  /// Switching between two identical keyframe names restarts the strike animation.
  matrix.addEventListener('click', () => {
    matrix.classList.toggle('restrike')
  })
}
