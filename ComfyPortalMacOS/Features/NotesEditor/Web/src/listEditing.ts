import { acceptCompletion, completionStatus } from '@codemirror/autocomplete'
import { EditorSelection } from '@codemirror/state'
import { keymap, ViewPlugin, type Command, type EditorView } from '@codemirror/view'
import { indentMore, indentLess } from '@codemirror/commands'
import { syntaxTree } from '@codemirror/language'
import { getCM } from '@replit/codemirror-vim'

const prefixPattern = /^([\t ]*)([-+*]|\d+[.)])(?:[\t ]+(?:\[([ xX])\][\t ]+)?|$)/

function inFence(view: Parameters<Command>[0], position: number) {
    for (let node = syntaxTree(view.state).resolveInner(position, -1); node; node = node.parent!) {
        if (node.name === 'FencedCode') return true
    }
    return false
}

function removeLevel(indent: string) {
    return indent.endsWith('\t') ? indent.slice(0, -1) : indent.replace(/ {1,4}$/, '')
}

function listKey(enter: boolean): Command {
    return view => {
        if (completionStatus(view.state) === 'active') return false
        const cm = getCM(view)
        if (cm && !cm.state.vim?.insertMode) return false
        const { state } = view
        let handled = true
        const transaction = state.changeByRange(range => {
            const line = state.doc.lineAt(range.head)
            const prefix = line.text.match(prefixPattern)
            if (!range.empty || !prefix || range.head < line.from + prefix[0].length || inFence(view, range.head)) {
                handled = false
                return { range }
            }
            const empty = !line.text.slice(prefix[0].length).trim()
            if (empty) {
                // Keep the bullet, step back one nesting level. At the root, leave the list.
                const insert = prefix[1] ? removeLevel(prefix[1]) + prefix[0].slice(prefix[1].length) : ''
                return { changes: { from: line.from, to: line.to, insert }, range: EditorSelection.cursor(line.from + insert.length) }
            }
            if (!enter) { handled = false; return { range } }
            const marker = /^\d/.test(prefix[2]) ? String(Number.parseInt(prefix[2]) + 1) + prefix[2].slice(-1) : prefix[2]
            const insert = '\n' + prefix[1] + marker + ' ' + (prefix[3] !== undefined ? '[ ] ' : '')
            return { changes: { from: range.head, insert }, range: EditorSelection.cursor(range.head + insert.length) }
        })
        if (!handled) return false
        view.dispatch(state.update(transaction, { scrollIntoView: true, userEvent: enter ? 'input' : 'delete' }))
        return true
    }
}

// CodeMirror's Escape-then-Tab accessibility shortcut conflicts with Vim's
// everyday Escape key. Keep Tab as indentation while Vim is enabled.
const vimTab = ViewPlugin.fromClass(class {
    readonly view: EditorView
    constructor(view: EditorView) {
        this.view = view
        view.dom.addEventListener('keydown', this.keydown, true)
    }
    keydown = (event: KeyboardEvent) => {
        if (event.key === 'Tab' && !event.ctrlKey && !event.metaKey && !event.altKey && getCM(this.view)) {
            this.view.setTabFocusMode(false)
        }
    }
    destroy() { this.view.dom.removeEventListener('keydown', this.keydown, true) }
})

export const listEditing = [vimTab, keymap.of([
    { key: 'Tab', run: view => acceptCompletion(view) || indentMore(view), shift: indentLess, preventDefault: true },
    { key: 'Enter', run: listKey(true) },
    { key: 'Backspace', run: listKey(false) },
])]
