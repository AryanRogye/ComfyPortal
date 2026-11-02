import { autocompletion, snippetCompletion, type CompletionContext } from '@codemirror/autocomplete'
import type { EditorView } from '@codemirror/view'
import type { Completion } from '@codemirror/autocomplete'
import { syntaxTree } from '@codemirror/language'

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
            ['bold', '**${text}**', 'Bold text'],
            ['italic', '*${text}*', 'Italic text'],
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
