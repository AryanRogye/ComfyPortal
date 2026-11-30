import { defineConfig } from 'vite'
import { fileURLToPath } from 'node:url'

export default defineConfig({
  base: './',
  server: {
    fs: {
      // Dev mode previews the real configs in <repo>/WhatsNew/ReleaseNotes.
      allow: [fileURLToPath(new URL('../../../../', import.meta.url))],
    },
  },
  build: {
    outDir: fileURLToPath(new URL('../../../Resources/WhatsNewDist/', import.meta.url)),
    emptyOutDir: true,
    assetsInlineLimit: Number.MAX_SAFE_INTEGER,
  },
})
