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
