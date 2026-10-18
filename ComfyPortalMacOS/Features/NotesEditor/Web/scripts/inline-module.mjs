import { readFile, readdir, rm, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { join, resolve } from 'node:path'

const outputDirectory = fileURLToPath(
  new URL('../../../../Resources/NotesEditorDist/', import.meta.url),
)
const htmlPath = join(outputDirectory, 'index.html')
const html = await readFile(htmlPath, 'utf8')
const moduleScripts = [
  ...html.matchAll(/<script\b[^>]*\btype="module"[^>]*\bsrc="([^"]+)"[^>]*><\/script>/g),
]
const stylesheets = [
  ...html.matchAll(/<link\b[^>]*\brel="stylesheet"[^>]*\bhref="([^"]+)"[^>]*>/g),
]

if (moduleScripts.length !== 1) {
  throw new Error(`Expected one Vite module script, found ${moduleScripts.length}`)
}
if (stylesheets.length !== 1) {
  throw new Error(`Expected one Vite stylesheet, found ${stylesheets.length}`)
}

const [tag, source] = moduleScripts[0]
const [styleTag, styleSource] = stylesheets[0]
if (!source.startsWith('./assets/') || !styleSource.startsWith('./assets/')) {
  throw new Error(`Unexpected Vite asset paths: ${source}, ${styleSource}`)
}

const assetsDirectory = join(outputDirectory, 'assets')
const scripts = (await readdir(assetsDirectory)).filter((file) => file.endsWith('.js'))
const styleFiles = (await readdir(assetsDirectory)).filter((file) => file.endsWith('.css'))
if (scripts.length !== 1) {
  throw new Error(`Expected one JavaScript bundle, found ${scripts.length}`)
}
if (styleFiles.length !== 1) {
  throw new Error(`Expected one CSS bundle, found ${styleFiles.length}`)
}

const scriptPath = resolve(outputDirectory, source)
const stylePath = resolve(outputDirectory, styleSource)
const script = (await readFile(scriptPath, 'utf8')).replace(/<\/script/gi, '<\\/script')
const styles = (await readFile(stylePath, 'utf8')).replace(/<\/style/gi, '<\\/style')
await writeFile(
  htmlPath,
  html
    .replace(tag, () => `<script type="module">\n${script}\n</script>`)
    .replace(styleTag, () => `<style>\n${styles}\n</style>`),
)
await rm(scriptPath)
await rm(stylePath)
