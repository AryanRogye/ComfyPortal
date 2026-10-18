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
    // The WebView loads one self-contained HTML file, including Monaco and Vim.
    chunkSizeWarningLimit: 3500,
  },
  resolve: {
    alias: {
      'monaco-editor/esm/vs/editor/editor.api':
        fileURLToPath(
          new URL(
            './node_modules/monaco-editor/esm/vs/editor/editor.api.js',
            import.meta.url
          )
        ),
    },
  },
})
