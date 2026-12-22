import { test, expect, type Page } from '@playwright/test'
import { pathToFileURL, fileURLToPath } from 'node:url'

const editorURL = pathToFileURL(fileURLToPath(new URL('../../../../Resources/NotesEditorDist/index.html', import.meta.url))).href

type Message = { action: string; content: string }
declare global {
    interface Window { testMessages: Message[]; testClipboard: string; rejectClipboard: boolean }
}
async function open(page: Page, content: string | null = '') {
    await page.addInitScript(({ content }) => {
        window.testMessages = []
        window.testClipboard = ''
        window.rejectClipboard = false
        // Simulate the existing native bridge, including its ready/load handshake.
        Object.defineProperty(window, 'webkit', { configurable: true, value: { messageHandlers: { notes: { postMessage(message: Message) {
            window.testMessages.push(message)
            if (message.action === 'ready' && content !== null) window.dispatchEvent(new CustomEvent('loadNote', { detail: { content } }))
            if (message.action === 'writeClipboard') window.testClipboard = message.content
            if (message.action === 'readClipboard') window.dispatchEvent(new CustomEvent('clipboardRead', { detail: { requestId: message.content, content: window.rejectClipboard ? null : window.testClipboard } }))
        } } } } })
        Object.defineProperty(navigator, 'clipboard', { configurable: true, value: { async readText() {
            if (window.rejectClipboard) throw new Error('Clipboard denied')
            return window.testClipboard
        } } })
    }, { content })
    await page.goto(editorURL)
    await expect(page.getByRole('textbox', { name: 'Note content' })).toBeVisible()
}
async function read(page: Page) {
    return page.evaluate(() => {
        const detail = { content: null as string | null }
        window.dispatchEvent(new CustomEvent('requestSave', { detail }))
        return detail.content
    })
}
async function load(page: Page, content: string) {
    await page.evaluate(content => window.dispatchEvent(new CustomEvent('loadNote', { detail: { content } })), content)
}
async function saves(page: Page) {
    return page.evaluate(() => window.testMessages.filter(message => message.action === 'save'))
}

test('Markdown styling, spellcheck, corrections, and exact save round trip', async ({ page }) => {
    const errors: string[] = []
    page.on('pageerror', error => errors.push(error.message))
    const content = '# Photosynthesis\n\nRegular **bold** *italic* ***both***.\n\nphotosyntheis\n\n`typppo`\n\n```\ntypppo\n```\n\n[link](https://example.com/typppo)\n\nQuotes: "hi" \\ slash <script> and 🐈 café'
    await open(page, content)
    expect(await read(page)).toBe(content)
    const styles = await page.evaluate(() => {
        const spans = [...document.querySelectorAll('.cm-line span')]
        const get = (word: string) => getComputedStyle(spans.find(span => span.textContent?.trim() === word)!)
        const heading = get('Photosynthesis'), bold = get('bold'), italic = get('italic'), both = get('both')
        return { heading: heading.fontSize, normal: getComputedStyle(document.querySelector('.cm-content')!).fontSize, bold: bold.fontWeight, italic: italic.fontStyle, both: [both.fontWeight, both.fontStyle] }
    })
    expect(styles.heading).toBe(styles.normal)
    expect(styles.bold).toBe('700')
    expect(styles.italic).toBe('italic')
    expect(styles.both).toEqual(['700', 'italic'])
    const typo = page.locator('.cm-lintRange-error').filter({ hasText: 'photosyntheis' })
    await expect(typo).toBeVisible()
    await expect(page.locator('.cm-lintRange-error').filter({ hasText: 'typppo' })).toHaveCount(0)
    await typo.hover()
    await page.getByRole('button', { name: 'Action: photosynthesis.', exact: true }).click()
    expect(await read(page)).toContain('\n\nphotosynthesis\n\n')
    await page.getByRole('textbox').click()
    await page.keyboard.press('Meta+s')
    expect((await saves(page)).at(-1)?.content).toBe(await read(page))
    expect(errors).toEqual([])
    await page.screenshot({ path: `test-results/editor-${test.info().project.name}.png` })
})

test('10-second autosave: load guard, unchanged skip, failure retry, acknowledgement, and empty note', async ({ page }) => {
    await page.clock.install()
    await open(page, null)
    await page.clock.runFor(10_100)
    expect(await saves(page)).toHaveLength(0)
    await load(page, 'Original')
    await page.clock.runFor(10_000)
    expect(await saves(page)).toHaveLength(0)
    await page.getByRole('textbox').fill('Edited **notes**')
    await page.clock.runFor(10_000)
    expect((await saves(page)).at(-1)?.content).toBe('Edited **notes**')
    const count = (await saves(page)).length
    await page.clock.runFor(10_000)
    expect(await saves(page)).toHaveLength(count + 1)
    await page.evaluate(() => window.dispatchEvent(new CustomEvent('noteSaved', { detail: { content: 'Edited **notes**' } })))
    await page.clock.runFor(10_000)
    expect(await saves(page)).toHaveLength(count + 1)
    await page.getByRole('textbox').fill('')
    await page.clock.runFor(10_000)
    expect((await saves(page)).at(-1)?.content).toBe('')
    await page.getByRole('textbox').fill('Newer edits')
    await page.evaluate(() => window.dispatchEvent(new CustomEvent('noteSaved', { detail: { content: '' } })))
    await page.clock.runFor(10_000)
    expect((await saves(page)).at(-1)?.content).toBe('Newer edits')
})

test('Vim motions, insert, internal yank/paste, named registers, undo, toggling, and note switch', async ({ page }) => {
    await open(page, 'alpha beta')
    await page.getByLabel('Vim Mode').check()
    await page.keyboard.type('w')
    await page.keyboard.type('iNEW ')
    await page.keyboard.press('Escape')
    expect(await read(page)).toBe('alpha NEW beta')
    await page.keyboard.type('u')
    expect(await read(page)).toBe('alpha beta')
    await page.keyboard.type('0yyp')
    expect(await read(page)).toBe('alpha beta\nalpha beta')
    await page.keyboard.type('p')
    expect(await read(page)).toBe('alpha beta\nalpha beta\nalpha beta')
    await page.keyboard.type('uu')
    await page.keyboard.type('0"ayw')
    await page.evaluate(() => { window.testClipboard = 'EXTERNAL' })
    await page.keyboard.type('"ap')
    expect(await read(page)).toBe('aalpha lpha beta')
    await page.getByLabel('Vim Mode').uncheck()
    await page.getByRole('textbox').fill('Temporary')
    await load(page, 'Second note')
    await page.getByRole('textbox').focus()
    await page.keyboard.press('Meta+z')
    expect(await read(page)).toBe('Second note')
    await page.getByLabel('Vim Mode').check()
    await load(page, 'Third note')
    await page.getByRole('textbox').focus()
    await page.keyboard.type('iHello ')
    await page.keyboard.press('Escape')
    expect(await read(page)).toBe('Hello Third note')
    await page.keyboard.press('Meta+s')
    expect((await saves(page)).at(-1)?.content).toBe('Hello Third note')
})

test('Vim yanks copy characterwise and linewise text to the system clipboard', async ({ page }) => {
    await open(page, 'alpha beta')
    await page.getByLabel('Vim Mode').check()
    const clipboard = () => page.evaluate(() => window.testClipboard)
    await page.keyboard.type('yw')
    expect(await clipboard()).toBe('alpha ')
    await page.evaluate(() => { window.testClipboard = 'outside' })
    await page.keyboard.type('yw')
    expect(await clipboard()).toBe('alpha ')
    await page.keyboard.type('yyp')
    expect(await clipboard()).toBe('alpha beta\n')
    expect(await read(page)).toBe('alpha beta\nalpha beta')
    await page.evaluate(() => { window.testClipboard = 'outside' })
    await page.keyboard.type('"_yy')
    expect(await clipboard()).toBe('outside')
    await page.keyboard.type('dw')
    expect(await clipboard()).toBe('outside')
})

test('Control-Q visual block insertion and append edit each selected line', async ({ page }) => {
    const original = 'alpha\nbravo\ncharlie'
    await open(page, original)
    await page.getByLabel('Vim Mode').check()
    await page.keyboard.press('Control+q')
    await page.keyboard.type('jjI> ')
    await expect.poll(() => read(page)).toBe('> alpha\n> bravo\n> charlie')
    await page.keyboard.press('Escape')
    await page.keyboard.type('u')
    expect(await read(page)).toBe(original)
    await page.keyboard.type('gg0')
    await page.keyboard.press('Control+q')
    await page.keyboard.type('jA!')
    await page.keyboard.press('Escape')
    expect(await read(page)).toBe('a!lpha\nb!ravo\ncharlie')
})

test('external clipboard p/P, multiline paste, and denied clipboard fallback', async ({ page }) => {
    await open(page, 'abc')
    await page.getByLabel('Vim Mode').check()
    await page.evaluate(() => { window.testClipboard = '**outside**' })
    await page.keyboard.type('p')
    await expect.poll(() => read(page)).toBe('a**outside**bc')
    await load(page, 'abc')
    await page.evaluate(() => { window.testClipboard = 'first\nsecond\n' })
    await page.keyboard.type('P')
    await expect.poll(() => read(page)).toBe('first\nsecond\nabc')
    await page.evaluate(() => { window.rejectClipboard = true })
    await page.keyboard.type('p')
    await expect(page.getByRole('status')).toContainText('⌘V')
})

 test('Vim find/replace commands containing p and ordinary paste events', async ({ page }) => {
    await open(page, 'alpha paper')
    await page.getByLabel('Vim Mode').check()
    await page.evaluate(() => { window.testClipboard = 'WRONG' })
    await page.keyboard.type('fp')
    await page.keyboard.type('iX')
    await page.keyboard.press('Escape')
    expect(await read(page)).toBe('alXpha paper')
    await load(page, 'abc')
    await page.keyboard.type('rp')
    expect(await read(page)).toBe('pbc')
    await page.getByRole('textbox').evaluate(element => {
        const data = new DataTransfer()
        data.setData('text/plain', '**pasted**')
        element.dispatchEvent(new ClipboardEvent('paste', { bubbles: true, cancelable: true, clipboardData: data }))
    })
    expect(await read(page)).toContain('**pasted**')
})

test('narrow-panel list wraps align with bullet text at every nesting level', async ({ page }) => {
    const content = '## Study notes\n    - Photosynthesis converts light energy into chemical energy that helps plants build sugars and store energy.\n        - These membranes contain chlorophyll, photosystems, and electron transport components for the light dependent reactions.\n12. The stroma is the fluid filled space surrounding the thylakoids where the Calvin cycle produces sugar.\n- [ ] Review all of the photosynthesis material before the exam and take another practice test.\n\n```\n    - This is literal code and must stay code even when it wraps across several rows in the editor.\n```'
    await page.setViewportSize({ width: 360, height: 950 })
    await open(page, content)
    await expect(page.locator('.notes-list-line')).toHaveCount(4)
    const checkAlignment = async () => {
        const rows = await page.locator('.notes-list-line').evaluateAll(lines => lines.map(line => {
            const text = line.textContent!
            const prefix = text.match(/^[\t ]*(?:[-+*]|\d+[.)])[\t ]+(?:\[[ xX]\][\t ]+)?/)![0]
            const walker = document.createTreeWalker(line, NodeFilter.SHOW_TEXT)
            const boxes: { left: number; top: number }[] = []
            let offset = 0
            while (walker.nextNode()) {
                const node = walker.currentNode
                for (let index = 0; index < node.textContent!.length; index++, offset++) {
                    if (offset < prefix.length || /\s/.test(node.textContent![index])) continue
                    const range = document.createRange()
                    range.setStart(node, index); range.setEnd(node, index + 1)
                    const rect = range.getBoundingClientRect()
                    boxes.push({ left: rect.left, top: rect.top })
                }
            }
            const first = boxes[0]
            const wrapped = boxes.filter(box => box.top > first.top + 2)
            return { firstX: first.left, wrappedX: Math.min(...wrapped.map(box => box.left)), wrappedRows: new Set(wrapped.map(box => box.top)).size }
        }))
        for (const row of rows) {
            expect(row.wrappedRows).toBeGreaterThan(0)
            expect(Math.abs(row.firstX - row.wrappedX)).toBeLessThan(2)
        }
    }
    await checkAlignment()
    await page.setViewportSize({ width: 500, height: 950 })
    await checkAlignment()
    for (const font of ['book', 'mono', 'system', 'modern']) {
        await page.getByRole('combobox', { name: 'Writing font' }).selectOption(font)
        await page.evaluate(() => new Promise<void>(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))))
        await checkAlignment()
    }
    expect(await read(page)).toBe(content)
    await expect(page.locator('.notes-list-line .md-code')).toHaveCount(0)
    await expect(page.locator('.cm-line').filter({ hasText: 'This is literal code' })).not.toHaveClass(/notes-list-line/)
    await page.screenshot({ path: `test-results/list-wrapping-${test.info().project.name}.png` })
})

test('list Enter, Backspace, Tab, Shift-Tab, and Vim insert mode behave consistently', async ({ page }) => {
    const original = '    - This is where Calvin cycle happens, using ATP, NADPH, and CO2 to produce sugar precursors'
    await open(page, original)
    const editor = page.getByRole('textbox')
    for (const vimMode of [false, true]) {
        await load(page, original)
        if (vimMode) await page.getByLabel('Vim Mode').check()
        else await editor.focus()
        if (vimMode) await page.keyboard.type('A')
        else await page.keyboard.press('Meta+ArrowDown')
        await page.keyboard.press('Enter')
        expect(await read(page)).toBe(original + '\n    - ')
        await page.keyboard.press('Backspace')
        expect(await read(page)).toBe(original + '\n- ')
        await page.keyboard.press('Tab')
        await expect(editor).toBeFocused()
        expect(await read(page)).toBe(original + '\n    - ')
        await page.keyboard.press('Tab')
        expect(await read(page)).toBe(original + '\n        - ')
        await page.keyboard.press('Shift+Tab')
        expect(await read(page)).toBe(original + '\n    - ')
        await page.keyboard.press('Enter')
        expect(await read(page)).toBe(original + '\n- ')
        await page.keyboard.press('Backspace')
        expect(await read(page)).toBe(original + '\n')
        await expect(editor).toBeFocused()
        if (vimMode) {
            await page.keyboard.press('Escape')
            await page.keyboard.press('Tab')
            await expect(editor).toBeFocused()
            expect(await read(page)).toBe(original + '\n    ')
            await page.keyboard.press('Shift+Tab')
            expect(await read(page)).toBe(original + '\n')
        }
    }
})

test('list editing preserves text, increments numbers, resets checkboxes, and skips fenced code', async ({ page }) => {
    await open(page, '12. Study')
    await page.getByRole('textbox').focus()
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.press('Enter')
    expect(await read(page)).toBe('12. Study\n13. ')
    await load(page, '- [x] Review')
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.press('Enter')
    expect(await read(page)).toBe('- [x] Review\n- [ ] ')
    await load(page, '    - Actual text')
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.press('Backspace')
    expect(await read(page)).toBe('    - Actual tex')
    await load(page, '```\n    - Literal\n```')
    await page.keyboard.press('Meta+ArrowUp')
    await page.keyboard.press('ArrowDown')
    await page.keyboard.press('Meta+ArrowRight')
    await page.keyboard.press('Enter')
    expect(await read(page)).not.toContain('\n    - \n```')
})

 test('indented notes retain bold, italic, combined emphasis, inline code, and spellcheck', async ({ page }) => {
    const content = '    - **chloroplast** *stroma* ***thylakoid*** photosyntheis `const x = 1`\n        - **nested** and *italic*\n\n```\n    - **literal** *literal*\n```'
    await open(page, content)
    for (const [word, weight, style] of [
        ['chloroplast', '700', 'normal'], ['stroma', '400', 'italic'],
        ['thylakoid', '700', 'italic'], ['nested', '700', 'normal'], ['italic', '400', 'italic'],
    ]) {
        const span = page.locator('.cm-line span').filter({ hasText: new RegExp('^' + word + '$') })
        await expect(span).toHaveCSS('font-weight', weight)
        await expect(span).toHaveCSS('font-style', style)
    }
    await expect(page.locator('.cm-lintRange-error').filter({ hasText: 'photosyntheis' })).toBeVisible()
    await expect(page.locator('.notes-list-line .md-code').filter({ hasText: 'const x = 1' })).toBeVisible()
    await expect(page.locator('.md-strong').filter({ hasText: 'literal' })).toHaveCount(0)
    expect(await read(page)).toBe(content)
})

test('preview renders Markdown without changing the document, saves while previewing, and preserves undo', async ({ page }) => {
    const content = '## Study notes\n\n    - **Photosynthesis** and *chloroplasts*\n        - Nested item\n\n- [x] Reviewed\n\n| Topic | Done |\n| --- | --- |\n| Calvin cycle | Yes |\n\n~~old~~\n\n```\nconst x = 1\n```\n\n<script>window.previewInjected = true</script>\n\n[unsafe](javascript:alert(1))'
    await open(page, content)
    await page.getByRole('button', { name: 'Preview', exact: true }).click()
    const preview = page.getByRole('article', { name: 'Markdown preview' })
    await expect(preview).toBeVisible()
    await expect(preview.locator('strong')).toHaveText('Photosynthesis')
    await expect(preview.locator('em')).toHaveText('chloroplasts')
    await expect(preview.locator('ul ul li')).toHaveText('Nested item')
    await expect(preview.getByRole('table')).toBeVisible()
    await expect(preview.getByRole('checkbox')).toBeChecked()
    await expect(preview.locator('del')).toHaveText('old')
    await expect(preview.locator('pre code')).toHaveText('const x = 1\n')
    await expect(preview.locator('script')).toHaveCount(0)
    expect(await preview.getByRole('link', { name: 'unsafe' }).getAttribute('href')).not.toContain('javascript:')
    expect(await read(page)).toBe(content)
    await page.keyboard.press('Meta+s')
    expect((await saves(page)).at(-1)?.content).toBe(content)
    await page.getByRole('button', { name: 'Edit', exact: true }).click()
    const editor = page.getByRole('textbox')
    await expect(editor).toBeFocused()
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.type(' new text')
    const updated = await read(page)
    await page.getByRole('button', { name: 'Preview', exact: true }).click()
    await expect(preview).toContainText('new text')
    await page.getByRole('button', { name: 'Edit', exact: true }).click()
    await expect(editor).toBeFocused()
    await page.keyboard.press('Meta+z')
    expect(await read(page)).not.toBe(updated)
    await load(page, '')
    await page.getByRole('button', { name: 'Preview', exact: true }).click()
    await expect(preview).toContainText('Your note is empty')
})

test('slash bold and italic commands work in lists, in Vim insert mode, and can be dismissed', async ({ page }) => {
    await open(page)
    const editor = page.getByRole('textbox')
    await editor.focus()
    await page.keyboard.type('/bold')
    await expect(page.getByRole('option', { name: /\/bold/ })).toBeVisible()
    await page.keyboard.press('Enter')
    await page.keyboard.type('chloroplast')
    expect(await read(page)).toBe('**chloroplast**')
    await expect(page.locator('.md-strong').filter({ hasText: /^chloroplast$/ })).toBeVisible()
    await load(page, '    - ')
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.type('/italic')
    await expect(page.getByRole('option', { name: /\/italic/ })).toBeVisible()
    await page.keyboard.press('Tab')
    await page.keyboard.type('stroma')
    expect(await read(page)).toBe('    - *stroma*')
    await page.getByLabel('Vim Mode').check()
    await load(page, '- ')
    await editor.focus()
    await page.keyboard.type('A/bold')
    await expect(page.getByRole('option', { name: /\/bold/ })).toBeVisible()
    await page.keyboard.press('Enter')
    await page.keyboard.type('ATP')
    expect(await read(page)).toBe('- **ATP**')
    await page.keyboard.press('Escape')
    await page.getByLabel('Vim Mode').uncheck()
    await load(page, '')
    await editor.focus()
    await page.keyboard.type('/italic')
    await expect(page.getByRole('option', { name: /\/italic/ })).toBeVisible()
    await page.keyboard.press('Escape')
    await expect(page.getByRole('listbox')).toHaveCount(0)
    expect(await read(page)).toBe('/italic')
    await load(page, '`/bold`')
    await page.keyboard.press('Meta+ArrowDown')
    await page.keyboard.press('ArrowLeft')
    await page.keyboard.type('x')
    await expect(page.getByRole('listbox')).toHaveCount(0)
})

test('light and dark appearance update live in the editor, slash menu, and preview', async ({ page }) => {
    await page.emulateMedia({ colorScheme: 'light' })
    await open(page, '**Hello**')
    await expect(page.locator('.cm-editor')).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)')
    await expect(page.locator('.cm-content')).toHaveCSS('color', 'rgb(36, 36, 36)')
    await page.emulateMedia({ colorScheme: 'dark' })
    await expect(page.locator('.cm-editor')).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)')
    await expect(page.locator('.cm-content')).toHaveCSS('color', 'rgb(229, 229, 231)')
    await page.getByRole('button', { name: 'Preview', exact: true }).click()
    await expect(page.getByRole('article')).toHaveCSS('color', 'rgb(229, 229, 231)')
    await page.screenshot({ path: `test-results/preview-dark-${test.info().project.name}.png` })
    await page.getByRole('button', { name: 'Edit', exact: true }).click()
    await load(page, '')
    await page.getByRole('textbox').focus()
    await page.keyboard.type('/bold')
    await expect(page.getByRole('listbox')).toBeVisible()
    await expect(page.locator('.cm-tooltip-autocomplete')).toHaveCSS('background-color', 'rgb(27, 28, 31)')
    await page.screenshot({ path: `test-results/slash-dark-${test.info().project.name}.png` })
    await page.emulateMedia({ colorScheme: 'light' })
    await expect(page.locator('.cm-content')).toHaveCSS('color', 'rgb(36, 36, 36)')
})

test('Command B and I apply slash-command formatting with selected text and Vim insert mode', async ({ page }) => {
    await open(page)
    const editor = page.getByRole('textbox')
    await editor.focus()
    await page.keyboard.press('Meta+b')
    await page.keyboard.type('chloroplast')
    expect(await read(page)).toBe('**chloroplast**')
    await load(page, '')
    await editor.focus()
    await page.keyboard.press('Meta+i')
    await page.keyboard.type('stroma')
    expect(await read(page)).toBe('*stroma*')
    await load(page, 'ATP')
    await editor.focus()
    await page.keyboard.press('Meta+a')
    await page.keyboard.press('Meta+b')
    expect(await read(page)).toBe('**ATP**')
    await page.keyboard.press('Meta+i')
    expect(await read(page)).toBe('***ATP***')
    await page.keyboard.press('Meta+z')
    expect(await read(page)).toBe('**ATP**')
    await page.getByLabel('Vim Mode').check()
    await load(page, '    - ')
    await editor.focus()
    await page.keyboard.type('A')
    await page.keyboard.press('Meta+b')
    await page.keyboard.type('NADPH')
    expect(await read(page)).toBe('    - **NADPH**')
    await page.keyboard.press('Meta+ArrowRight')
    await page.keyboard.type(' ')
    await page.keyboard.press('Meta+i')
    await page.keyboard.type('sugar')
    expect(await read(page)).toBe('    - **NADPH** *sugar*')
    await page.keyboard.press('Meta+s')
    expect((await saves(page)).at(-1)?.content).toBe(await read(page))
})

test('biology vocabulary avoids false alarms while real misspellings retain corrections', async ({ page }) => {
    const content = "Photosystem photosystems thylakoid thylakoids Chemiosmosis Noncyclic Photorespiration Rubisco oxygenic carotenoids PSII's H2O CO2 ATP NADPH café cafe\u0301\nCaratenoids orangle thylakoidd"
    await open(page, content)
    await expect(page.locator('.cm-lintRange-error')).toHaveCount(3)
    for (const typo of ['Caratenoids', 'orangle', 'thylakoidd']) {
        await expect(page.locator('.cm-lintRange-error').filter({ hasText: new RegExp('^' + typo + '$') })).toBeVisible()
    }
    await page.locator('.cm-lintRange-error').filter({ hasText: 'Caratenoids' }).hover()
    await page.getByRole('button', { name: /Action: Carotenoids\./i }).click()
    await expect(page.locator('.cm-lintRange-error')).toHaveCount(2)
    expect(await read(page)).toContain('Carotenoids orangle thylakoidd')
})

test('Learn word clears all occurrences without editing text and persists after reload', async ({ page }) => {
    const content = 'Zorboplast zorboplast zorboplast’s\nphotossystem'
    await open(page, content)
    await expect(page.locator('.cm-lintRange-error')).toHaveCount(4)
    await page.locator('.cm-lintRange-error').filter({ hasText: /^Zorboplast$/ }).hover()
    await page.getByRole('button', { name: /Action: Learn “Zorboplast”/ }).click()
    await expect(page.locator('.cm-lintRange-error')).toHaveCount(1)
    expect(await read(page)).toBe(content)
    await page.reload()
    await expect(page.getByRole('textbox')).toBeVisible()
    await expect(page.locator('.cm-lintRange-error')).toHaveCount(1)
    await expect(page.locator('.cm-lintRange-error')).toHaveText('photossystem')
    expect(await read(page)).toBe(content)
})
