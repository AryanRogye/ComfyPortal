/**
 * ComfyPortal Document Test — JavaScript
 *
 * Open this file directly in ComfyPortal. WKWebView should display the
 * raw source (or a formatted view), confirming the JS UTI handler works.
 *
 * The module below is a self-contained mini-demo that exercises a variety
 * of modern ECMAScript features so you can spot-check syntax highlighting.
 */

"use strict";

// ── Design-token colours (mirrors test.css) ──────────────────────────────
const TOKENS = Object.freeze({
  brand:   "#4f8ef7",
  accent:  "#f74f8e",
  bg:      "#0d1117",
  surface: "#161b22",
  text:    "#e6edf3",
  muted:   "#8b949e",
});

// ── Utility helpers ───────────────────────────────────────────────────────
const clamp   = (v, lo, hi) => Math.min(Math.max(v, lo), hi);
const lerp    = (a, b, t)   => a + (b - a) * t;
const random  = (lo, hi)    => lo + Math.random() * (hi - lo);
const wait    = (ms)        => new Promise(r => setTimeout(r, ms));

// ── Fibonacci generator ───────────────────────────────────────────────────
function* fibonacci() {
  let [a, b] = [0, 1];
  for (;;) {
    yield a;
    [a, b] = [b, a + b];
  }
}

function firstN(gen, n) {
  const out = [];
  for (const v of gen) {
    out.push(v);
    if (out.length >= n) break;
  }
  return out;
}

// ── DocumentType model ────────────────────────────────────────────────────
class DocumentType {
  #ext; #uti; #status;

  constructor({ ext, uti }) {
    this.#ext    = ext;
    this.#uti    = uti;
    this.#status = "pending";
  }

  get ext()    { return this.#ext; }
  get uti()    { return this.#uti; }
  get status() { return this.#status; }

  markOpen()   { this.#status = "opened";  return this; }
  markFail()   { this.#status = "failed";  return this; }

  toJSON() {
    return { ext: this.#ext, uti: this.#uti, status: this.#status };
  }

  toString() {
    const icon = this.#status === "opened" ? "✅" : this.#status === "failed" ? "❌" : "⏳";
    return `${icon} .${this.#ext.padEnd(5)} (${this.#uti})`;
  }
}

// ── Registry ──────────────────────────────────────────────────────────────
const REGISTRY = [
  { ext: "pdf",   uti: "com.adobe.pdf"                  },
  { ext: "html",  uti: "public.html"                    },
  { ext: "xhtml", uti: "public.xhtml"                   },
  { ext: "svg",   uti: "public.svg-image"               },
  { ext: "webp",  uti: "org.webmproject.webp"           },
  { ext: "png",   uti: "public.png"                     },
  { ext: "jpg",   uti: "public.jpeg"                    },
  { ext: "gif",   uti: "com.compuserve.gif"             },
  { ext: "txt",   uti: "public.plain-text"              },
  { ext: "xml",   uti: "public.xml"                     },
  { ext: "css",   uti: "public.css"                     },
  { ext: "js",    uti: "com.netscape.javascript-source" },
].map(d => new DocumentType(d));

// ── Async runner ──────────────────────────────────────────────────────────
async function runChecklist() {
  console.group("ComfyPortal Document-Type Checklist");

  for (const doc of REGISTRY) {
    await wait(80);                        // simulate async open
    console.log(doc.toString());
  }

  const fibs = firstN(fibonacci(), 15);
  console.log("\nFibonacci (15):", fibs.join(", "));
  console.log("Token palette:", TOKENS);
  console.groupEnd();
}

runChecklist().catch(console.error);

export { DocumentType, REGISTRY, fibonacci, clamp, lerp, random, wait };
