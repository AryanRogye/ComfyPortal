import { autocompletion, snippet, snippetCompletion, closeCompletion, type CompletionContext } from '@codemirror/autocomplete'
import { keymap, type Command, type EditorView } from '@codemirror/view'
import type { Completion } from '@codemirror/autocomplete'
import { EditorSelection } from '@codemirror/state'
import { syntaxTree } from '@codemirror/language'

const formattingTemplates = { bold: '**${text}**', italic: '*${text}*' }

function formatSelection(kind: keyof typeof formattingTemplates): Command {
    return view => {
        closeCompletion(view)
        const { state } = view
        if (state.selection.ranges.every(range => range.empty)) {
            const range = state.selection.main
            snippet(formattingTemplates[kind])(view, null, range.from, range.to)
        } else {
            const delimiter = kind === 'bold' ? '**' : '*'
            view.dispatch(state.update(state.changeByRange(range => {
                const text = state.sliceDoc(range.from, range.to)
                return {
                    changes: { from: range.from, to: range.to, insert: delimiter + text + delimiter },
                    range: EditorSelection.range(range.from + delimiter.length, range.from + delimiter.length + text.length),
                }
            }), { userEvent: 'input' }))
        }
        return true
    }
}

export const formattingShortcuts = keymap.of([
    { key: 'Mod-b', run: formatSelection('bold'), preventDefault: true },
    { key: 'Mod-i', run: formatSelection('italic'), preventDefault: true },
])

function commands(context: CompletionContext) {
    const match = context.matchBefore(/\/[a-z]*$/i)
    if (!match || (match.from > 0 && !/\s/.test(context.state.sliceDoc(match.from - 1, match.from)))) return null
    for (let node = syntaxTree(context.state).resolveInner(context.pos, -1); node; node = node.parent!) {
        if (['FencedCode', 'InlineCode', 'URL', 'Autolink', 'HTMLTag', 'HTMLBlock'].includes(node.name)) return null
    }
    return {
        from: match.from + 1,
        validFor: /^[a-z]*$/i,
        options: [
            ['bold', formattingTemplates.bold, 'Bold text'],
            ['italic', formattingTemplates.italic, 'Italic text'],
            ['heading', '## ${Heading}', 'Heading'],
            ['list', '- ${text}', 'Bullet list'],
            ['checklist', '- [ ] ${task}', 'Checklist'],
            ['quote', '> ${text}', 'Quote'],
            ['code', '`${code}`', 'Inline code'],
        ].map(([label, template, detail]) => {
            const completion = snippetCompletion(template, { label, displayLabel: '/' + label, detail, type: 'text' })
            const apply = completion.apply
            return { ...completion, apply: (view: EditorView, option: Completion, from: number, to: number) => {
                // Completion filtering omits the slash; replacement removes it too.
                if (typeof apply === 'function') apply(view, option, from - 1, to)
            } }
        }),
    }
}

export const slashCommands = autocompletion({ override: [commands], activateOnTypingDelay: 60, interactionDelay: 0, icons: false })
