import { EditorView, Decoration, ViewPlugin, type DecorationSet, type ViewUpdate } from '@codemirror/view'
import { StateEffect } from '@codemirror/state'
import { syntaxTree } from '@codemirror/language'

export const refreshListWrapping = StateEffect.define<null>()

// Offset soft-wrapped rows without adding spaces or changing saved Markdown.
export const listWrapping = ViewPlugin.fromClass(class {
    decorations: DecorationSet
    constructor(view: EditorView) { this.decorations = this.build(view) }
    update(update: ViewUpdate) {
        if (update.transactions.some(transaction => transaction.effects.some(effect => effect.is(refreshListWrapping))) || update.docChanged || update.viewportChanged || update.geometryChanged || syntaxTree(update.startState) !== syntaxTree(update.state)) {
            this.decorations = this.build(update.view)
        }
    }
    build(view: EditorView) {
        const marks = []
        const font = getComputedStyle(view.contentDOM)
        const context = document.createElement('canvas').getContext('2d')!
        context.font = `${font.fontWeight} ${font.fontSize} ${font.fontFamily}`
        const tree = syntaxTree(view.state)
        for (const { from, to } of view.visibleRanges) {
            for (let position = view.state.doc.lineAt(from).from; position <= to;) {
                const line = view.state.doc.lineAt(position)
                const prefix = line.text.match(/^[\t ]*(?:[-+*]|\d+[.)])[\t ]+(?:\[[ xX]\][\t ]+)?/)
                if (prefix) {
                    let node = tree.resolveInner(line.from + prefix[0].length, 1)
                    let fenced = false
                    for (; node.parent; node = node.parent) {
                        if (node.name === 'FencedCode') fenced = true
                    }
                    if (!fenced) {
                        let column = 0
                        const expanded = prefix[0].replace(/\t|./g, character => {
                            const width = character === '\t' ? view.state.tabSize - column % view.state.tabSize : 1
                            column += width
                            return character === '\t' ? ' '.repeat(width) : character
                        })
                        const width = context.measureText(expanded).width
                        marks.push(Decoration.line({ attributes: {
                            class: 'notes-list-line',
                            style: `padding-left: ${16 + width}px; text-indent: -${width}px`,
                        } }).range(line.from))
                    }
                }
                if (line.to >= view.state.doc.length) break
                position = line.to + 1
            }
        }
        return Decoration.set(marks, true)
    }
}, { decorations: plugin => plugin.decorations })
