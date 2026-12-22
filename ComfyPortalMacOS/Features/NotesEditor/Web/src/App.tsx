import { useEffect, useRef, useState } from 'react'
import { Compartment, EditorState, Prec } from '@codemirror/state'
import { EditorView, keymap, drawSelection, placeholder } from '@codemirror/view'
import { defaultKeymap, history, historyKeymap } from '@codemirror/commands'
import { markdown } from '@codemirror/lang-markdown'
import { HighlightStyle, syntaxHighlighting, indentUnit } from '@codemirror/language'
import { tags } from '@lezer/highlight'
import { vim } from '@replit/codemirror-vim'
import { lintKeymap } from '@codemirror/lint'
import { spelling } from './spelling'
import { vimClipboard } from './vimClipboard'
import { slashCommands, formattingShortcuts } from './slashCommands'
import { MarkdownPreview } from './MarkdownPreview'
import { listEditing } from './listEditing'
import { listWrapping, refreshListWrapping } from './listWrapping'
import './App.css'

declare global {
    interface Window {
        webkit?: { messageHandlers: { notes: { postMessage: (message: { action: string; content: string }) => void } } }
    }
}

const highlighting = HighlightStyle.define([
    { tag: tags.heading, class: 'md-heading' },
    { tag: tags.strong, class: 'md-strong' },
    { tag: tags.emphasis, class: 'md-emphasis' },
    { tag: tags.processingInstruction, class: 'md-mark' },
    { tag: tags.monospace, class: 'md-code' },
    { tag: tags.link, class: 'md-link' },
    { tag: tags.url, class: 'md-link' },
    { tag: tags.strikethrough, textDecoration: 'line-through' },
])

const writingFonts = ['modern', 'book', 'mono', 'system'] as const
type WritingFont = typeof writingFonts[number]
function savedFont(): WritingFont {
    try {
        const value = localStorage.getItem('notes-writing-font')
        return writingFonts.includes(value as WritingFont) ? value as WritingFont : 'modern'
    } catch { return 'modern' }
}

function App() {
    const host = useRef<HTMLDivElement>(null)
    const viewRef = useRef<EditorView | null>(null)
    const vimEnabledRef = useRef(false)
    const vimConfig = useRef(new Compartment())
    const [writingFont, setWritingFont] = useState<WritingFont>(savedFont)
    const [preview, setPreview] = useState(false)
    const [content, setContent] = useState('')
    const [vimEnabled, setVimEnabled] = useState(false)
    const [clipboardHint, setClipboardHint] = useState('')

    useEffect(() => {
        if (!host.current) return
        let savedContent: string | null = null
        const appearance = new Compartment()
        const darkMode = window.matchMedia('(prefers-color-scheme: dark)')
        const save = () => {
            if (savedContent === null) return false
            window.webkit?.messageHandlers.notes.postMessage({ action: 'save', content: view.state.doc.toString() })
            return true
        }
        const configuration = () => [
            appearance.of(EditorView.theme({}, { dark: darkMode.matches })),
            vimConfig.current.of(vimEnabledRef.current ? [EditorState.allowMultipleSelections.of(true), vim({ status: true }), vimClipboard(setClipboardHint)] : []),
            Prec.highest([formattingShortcuts, listEditing]),
            EditorView.updateListener.of(update => {
                if (update.docChanged) setContent(update.state.doc.toString())
            }),
            indentUnit.of('    '), EditorState.tabSize.of(4),
            history(), drawSelection(), EditorView.lineWrapping, placeholder('Start writing…'),
            markdown({ extensions: [{ remove: ['IndentedCode'] }] }), syntaxHighlighting(highlighting), spelling(), listWrapping, slashCommands,
            keymap.of([...defaultKeymap, ...historyKeymap, ...lintKeymap]),
            EditorView.contentAttributes.of({ 'aria-label': 'Note content', spellcheck: 'false' }),
            EditorView.theme({ '&': { height: '100%' }, '.cm-scroller': { overflow: 'auto' } }),
        ]
        const view = new EditorView({ parent: host.current, state: EditorState.create({ extensions: configuration() }) })
        viewRef.current = view
        const updateAppearance = () => view.dispatch({ effects: appearance.reconfigure(EditorView.theme({}, { dark: darkMode.matches })) })
        darkMode.addEventListener('change', updateAppearance)
        const loadNote = (event: Event) => {
            const content = (event as CustomEvent<{ content: string }>).detail.content
            savedContent = content
            setContent(content)
            // Reuse the full configuration but clear undo history between notes.
            view.setState(EditorState.create({ doc: content, extensions: configuration() }))
        }
        const requestSave = (event: Event) => {
            (event as CustomEvent<{ content: string | null }>).detail.content = savedContent === null ? null : view.state.doc.toString()
        }
        const noteSaved = (event: Event) => {
            savedContent = (event as CustomEvent<{ content: string }>).detail.content
        }
        const saveShortcut = (event: KeyboardEvent) => {
            if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 's') {
                event.preventDefault()
                event.stopPropagation()
                save()
            }
        }
        window.addEventListener('keydown', saveShortcut, true)
        window.addEventListener('loadNote', loadNote)
        window.addEventListener('requestSave', requestSave)
        window.addEventListener('noteSaved', noteSaved)
        const timer = window.setInterval(() => {
            if (savedContent !== null && view.state.doc.toString() !== savedContent) save()
        }, 10_000)
        window.webkit?.messageHandlers.notes.postMessage({ action: 'ready', content: 'ready' })
        return () => {
            window.clearInterval(timer)
            darkMode.removeEventListener('change', updateAppearance)
            window.removeEventListener('keydown', saveShortcut, true)
            window.removeEventListener('loadNote', loadNote)
            window.removeEventListener('requestSave', requestSave)
            window.removeEventListener('noteSaved', noteSaved)
            viewRef.current = null
            view.destroy()
        }
    }, [])

    useEffect(() => {
        try { localStorage.setItem('notes-writing-font', writingFont) } catch { /* Preferences may be unavailable in private WebViews. */ }
        const frame = requestAnimationFrame(() => {
            const view = viewRef.current
            if (!view) return
            view.dispatch({ effects: refreshListWrapping.of(null) })
            view.requestMeasure()
        })
        return () => cancelAnimationFrame(frame)
    }, [writingFont])

    const toggleVim = (enabled: boolean) => {
        vimEnabledRef.current = enabled
        setVimEnabled(enabled)
        setClipboardHint('')
        viewRef.current?.dispatch({ effects: vimConfig.current.reconfigure(enabled ? [EditorState.allowMultipleSelections.of(true), vim({ status: true }), vimClipboard(setClipboardHint)] : []) })
        viewRef.current?.focus()
    }

    return <main className="notes-app" data-writing-font={writingFont}>
        <div className="notes-toolbar">
            <div className="notes-view-toggle" role="group" aria-label="Note view">
                <button type="button" aria-pressed={!preview} onClick={() => {
                    setPreview(false)
                    requestAnimationFrame(() => viewRef.current?.focus())
                }}>Edit</button>
                <button type="button" aria-pressed={preview} onClick={() => setPreview(true)}>Preview</button>
            </div>
            <select className="writing-font" aria-label="Writing font" value={writingFont} onChange={event => setWritingFont(event.target.value as WritingFont)}>
                <option value="modern">Modern</option>
                <option value="book">Book</option>
                <option value="mono">Mono</option>
                <option value="system">System</option>
            </select>
            <span className="clipboard-hint" role="status">{clipboardHint}</span>
            <label hidden={preview}><input type="checkbox" checked={vimEnabled} onChange={event => toggleVim(event.target.checked)} />Vim Mode</label>
        </div>
        <div className="notes-editor" ref={host} hidden={preview} />
        {preview && <MarkdownPreview content={content} />}
    </main>
}

export default App
