import { StateEffect } from '@codemirror/state'
import type { EditorView } from '@codemirror/view'
import nspell from 'nspell'
import aff from '../node_modules/dictionary-en/index.aff?raw'
import dic from '../node_modules/dictionary-en/index.dic?raw'
import { linter, forceLinting, type Diagnostic } from '@codemirror/lint'
import { studyVocabulary } from './studyVocabulary'
import { ensureSyntaxTree } from '@codemirror/language'

// The dictionary is bundled; note content never leaves the app.
const spell = nspell(aff, dic)
for (const word of [...studyVocabulary, 'café', 'cafés', 'résumé', 'résumés', 'naïve', 'naïveté']) spell.add(word)
const dictionaryChanged = StateEffect.define<null>()

const learnedKey = 'notes-learned-spelling'
const learned = new Set<string>()
try {
    const words: unknown = JSON.parse(localStorage.getItem(learnedKey) ?? '[]')
    if (Array.isArray(words)) {
        for (const word of words) {
            if (typeof word === 'string' && word.length <= 128 && /^[\p{L}\p{M}'’]+$/u.test(word)) learned.add(word)
        }
    }
} catch { /* An unavailable or malformed preference must not prevent editing. */ }
for (const word of learned) spell.add(word)

function normalized(word: string) { return word.normalize('NFC').replaceAll('’', "'") }
function correct(word: string) {
    const text = normalized(word)
    return spell.correct(text) || (/['’]s$/i.test(text) && spell.correct(text.slice(0, -2)))
}
function learn(word: string, view: EditorView) {
    const text = normalized(word).toLocaleLowerCase('en-US')
    learned.add(text)
    spell.add(text)
    try { localStorage.setItem(learnedKey, JSON.stringify([...learned])) } catch { /* Still learned for this session. */ }
    view.dispatch({ effects: dictionaryChanged.of(null) })
    forceLinting(view)
}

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
        for (const match of prose.matchAll(/[\p{L}][\p{L}\p{M}\p{N}]*(?:['’][\p{L}\p{M}]+)*/gu)) {
            const word = match[0]
            const from = match.index, to = from + word.length
            if (word.length < 2 || /^[A-Z]+(?:['’]s)?$/.test(word) || /\p{N}/u.test(word) || !/^[\p{Script=Latin}\p{M}'’]+$/u.test(word) || excluded.some(range => from < range.to && to > range.from) || correct(word)) continue
            diagnostics.push({
                from, to, severity: 'error', source: 'Spelling',
                message: `Possible spelling mistake: “${word}”`,
                // Suggestions are computed only when opening a diagnostic, not for every keystroke.
                get actions() {
                    return [...spell.suggest(normalized(word)).slice(0, 5).map(suggestion => ({
                        name: suggestion,
                        apply(editor: EditorView, start: number, end: number) { editor.dispatch({ changes: { from: start, to: end, insert: suggestion } }) },
                    })), {
                        name: `Learn “${word}”`,
                        apply(editor: EditorView) { learn(word, editor) },
                    }]
                },
            })
        }
        return diagnostics
    }, {
        delay: 450,
        needsRefresh: update => update.transactions.some(transaction => transaction.effects.some(effect => effect.is(dictionaryChanged))),
    })
}
