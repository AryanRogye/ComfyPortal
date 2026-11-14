# ComfyPortal Document-Type Test Suite

Test files for every format registered in ComfyPortal's `CFBundleDocumentTypes`.
Open each file from Finder via **Right-click → Open With → ComfyPortal**.

> [!TIP]
> Open `test.html` first — it embeds the PNG, SVG, GIF, WebP, and JPEG inline and
> loads `test.css` / `test.js` as local resources, letting you verify four
> document types in a single render pass.

---

## Checklist

| # | File | Extension | UTI | Opens? | Notes |
|---|------|-----------|-----|--------|-------|
| 1 | `test.pdf` | `.pdf` | `com.adobe.pdf` | ☐ | 3-page PDF with text & coloured shapes |
| 2 | `test.html` | `.html` | `public.html` | ☐ | References `test.css`, `test.js`, and all five images |
| 3 | `test.xhtml` | `.xhtml` | `public.xhtml` | ☐ | XHTML 1.1 with inline script & Unicode stress test |
| 4 | `test.svg` | `.svg` | `public.svg-image` | ☐ | Multi-shape SVG: gradients, filters, clip-paths, animated star |
| 5 | `test.webp` | `.webp` | `org.webmproject.webp` | ☐ | Lossless VP8L diagonal-gradient |
| 6 | `test.png` | `.png` | `public.png` | ☐ | RGBA hue-wheel gradient with circle & crosshair |
| 7 | `test.jpg` | `.jpg` | `public.jpeg` | ☐ | Baseline DCT JPEG, RGB colour gradient |
| 8 | `test.gif` | `.gif` | `com.compuserve.gif` | ☐ | Animated GIF89a — 8-frame spinning colour disc, looping |
| 9 | `test.txt` | `.txt` | `public.plain-text` | ☐ | UTF-8 plain text with Unicode and Fibonacci sequence |
| 10 | `test.xml` | `.xml` | `public.xml` | ☐ | Well-formed XML listing all 12 document types |
| 11 | `test.css` | `.css` | `public.css` | ☐ | Full stylesheet with tokens, components, animations |
| 12 | `test.js` | `.js` | `com.netscape.javascript-source` | ☐ | ES module with classes, generators, async/await |

**Check off each row once ComfyPortal opens and renders it correctly.**

---

## What to look for

### test.pdf
- Three pages navigate correctly (scroll or use PDF controls).
- Page 3 shows a **red rectangle** and **blue triangle**.

### test.html
- Five embedded images render (PNG gradient, SVG diagram, animated GIF, WebP, JPEG).
- The info `<pre>` block shows `--color-brand: #4f8ef7` (confirms `test.css` loaded).
- Console has the `ComfyPortal Document-Type Checklist` log from `test.js`.

### test.xhtml
- Renders identically to HTML (dark background, blue heading).
- Inline `<pre>` shows the `contentType` and current URL.

### test.svg
- Gradient background, hexagon with glow, 5-pointed star.
- Star rotates continuously if `animateTransform` is supported.

### test.webp / test.png / test.jpg
- Colourful gradient images, no grey boxes or broken-image icons.

### test.gif
- Animated colour disc spins through hues in a loop (~8 fps).

### test.txt / test.xml / test.css / test.js
- Raw source text is readable (monospaced, not garbled).

---

## Secondary test: open while ComfyPortal is already running

1. Launch ComfyPortal and navigate to any page.
2. In Finder, double-click (or Open With) a test file.
3. Verify that ComfyPortal brings itself to the front and opens the file
   in a **new tab / window** without crashing or duplicating the existing session.

---

## File inventory

```
ComfyPortalDocumentTests/
├── README.md        <- this file
├── test.pdf         <- 3-page PDF  (1.4 KB)
├── test.html        <- HTML5       (5.1 KB)
├── test.xhtml       <- XHTML 1.1   (3.6 KB)
├── test.svg         <- SVG 1.1     (4.8 KB)
├── test.webp        <- VP8L WebP   (8.5 KB)
├── test.png         <- RGBA PNG    (5.3 KB)
├── test.jpg         <- JFIF JPEG   (1.8 KB)
├── test.gif         <- GIF89a      (4.4 KB)  animated
├── test.txt         <- UTF-8 text  (0.5 KB)
├── test.xml         <- XML 1.0     (1.5 KB)
├── test.css         <- CSS3        (3.9 KB)
└── test.js          <- ES2022 JS   (3.9 KB)
```

> [!NOTE]
> These files are **read-only test fixtures** — no ComfyPortal source code
> was modified to create them.
