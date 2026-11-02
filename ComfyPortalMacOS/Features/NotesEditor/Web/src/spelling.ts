import type { EditorView } from '@codemirror/view'
import nspell from 'nspell'
import aff from '../node_modules/dictionary-en/index.aff?raw'
import dic from '../node_modules/dictionary-en/index.dic?raw'
import { linter, type Diagnostic } from '@codemirror/lint'
import { ensureSyntaxTree } from '@codemirror/language'

// The dictionary is bundled; note content never leaves the app.
const spell = nspell(aff, dic)

export function spelling() {
    return linter(view => {
        const diagnostics: Diagnostic[] = []
        const doc = view.state.doc.toString()
        const tree = ensureSyntaxTree(view.state, doc.length, 100)
        const excluded: { from: number; to: number }[] = []
        tree?.iterate({ enter(node) {
            if (['FencedCode', 'CodeBlock', 'InlineCode', 'URL', 'Autolink', 'HTMLBlock', 'HTMLTag'].includes(node.name)) {
                excluded.push({ from: node.from, to: node.to })
                return false
            }
        } })
        const prose = doc.replace(/https?:\/\/\S+/g, match => ' '.repeat(match.length))
        for (const match of prose.matchAll(/[A-Za-z]+(?:['’][A-Za-z]+)*/g)) {
            const word = match[0]
            const from = match.index, to = from + word.length
            if (word.length < 2 || /^[A-Z]+$/.test(word) || excluded.some(range => from < range.to && to > range.from) || spell.correct(word.replaceAll('’', "'"))) continue
            diagnostics.push({
                from, to, severity: 'error', source: 'Spelling',
                message: `Possible spelling mistake: “${word}”`,
                // Suggestions are computed only when opening a diagnostic, not for every keystroke.
                get actions() {
                    return spell.suggest(word.replaceAll('’', "'")).slice(0, 5).map(suggestion => ({
                        name: suggestion,
                        apply(editor: EditorView, start: number, end: number) { editor.dispatch({ changes: { from: start, to: end, insert: suggestion } }) },
                    }))
                },
            })
        }
        return diagnostics
    }, { delay: 450 })
}
