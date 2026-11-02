import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'
import { fileURLToPath } from 'node:url'

export default defineConfig({
  base: './',
  plugins: [react()],
  build: {
    outDir: fileURLToPath(new URL('../../../Resources/NotesEditorDist/', import.meta.url)),
    emptyOutDir: true,
    assetsInlineLimit: Number.MAX_SAFE_INTEGER,
    // The WebView loads one self-contained HTML file, including CodeMirror, Vim, and the spelling dictionary.
    chunkSizeWarningLimit: 3500,
  },
})
