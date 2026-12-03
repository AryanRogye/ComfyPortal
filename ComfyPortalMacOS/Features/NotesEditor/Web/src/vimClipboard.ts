import { Prec } from '@codemirror/state'
import { EditorView, ViewPlugin } from '@codemirror/view'
import { getCM, Vim } from '@replit/codemirror-vim'

// WKWebView blocks navigator.clipboard on local pages. Ask the existing native
// bridge first, falling back to the browser API when previewing outside the app.
async function readClipboard(): Promise<string> {
    const bridge = window.webkit?.messageHandlers.notes
    if (!bridge) return navigator.clipboard.readText()
    return new Promise<string>((resolve, reject) => {
        const requestId = crypto.randomUUID()
        const cleanup = () => {
            clearTimeout(timer)
            window.removeEventListener('clipboardRead', received)
        }
        const received = (event: Event) => {
            const detail = (event as CustomEvent<{ requestId: string; content: string }>).detail
            if (detail.requestId !== requestId) return
            cleanup()
            if (typeof detail.content === 'string') resolve(detail.content)
            else reject(new Error('Clipboard unavailable'))
        }
        const timer = window.setTimeout(() => {
            cleanup()
            // Older app builds do not have the readClipboard action.
            if (navigator.clipboard?.readText) void navigator.clipboard.readText().then(resolve, reject)
            else reject(new Error('Clipboard unavailable'))
        }, 1000)
        window.addEventListener('clipboardRead', received)
        try { bridge.postMessage({ action: 'readClipboard', content: requestId }) }
        catch (error) { cleanup(); reject(error) }
    })
}

async function writeClipboard(text: string) {
    const bridge = window.webkit?.messageHandlers.notes
    if (bridge) bridge.postMessage({ action: 'writeClipboard', content: text })
    else await navigator.clipboard.writeText(text)
}

// Prefer a new local yank/delete until the user returns from another app.
// Explicit named registers keep their normal Vim behavior.
export function vimClipboard(showHint: (hint: string) => void) {
    return Prec.highest(ViewPlugin.fromClass(class {
        readonly registers = Vim.getRegisterController()
        readonly originalPushText = this.registers.pushText
        lastRegister = this.registers.getRegister().toString()
        pending = false
        localPreferred = false
        destroyed = false
        readonly view: EditorView
        constructor(view: EditorView) {
            this.view = view
            this.registers.pushText = this.pushText
            view.dom.addEventListener('keydown', this.keydown, true)
            view.dom.addEventListener('focusin', this.focus)
        }
        // The register write is the point at which Vim has resolved the motion.
        // Observe it rather than guessing from key presses or register diffs.
        pushText: typeof this.registers.pushText = (name, operator, text, linewise, blockwise) => {
            this.originalPushText.call(this.registers, name, operator, text, linewise, blockwise)
            if (operator !== 'yank' || name === '_' || !this.view.hasFocus) return
            this.localPreferred = true
            const copied = linewise && !text.endsWith('\n') ? text + '\n' : text
            if (!copied) return
            showHint('')
            void writeClipboard(copied).catch(() => {
                if (!this.destroyed) showHint('Could not copy yank to the system clipboard.')
            })
        }
        focus = () => {
            this.localPreferred = false
            this.lastRegister = Vim.getRegisterController().getRegister().toString()
        }
        keydown = (event: KeyboardEvent) => {
            const cm = getCM(this.view)
            const state = cm?.state.vim
            if (!cm || !state || state.insertMode || event.metaKey || event.ctrlKey || event.altKey || !['p', 'P'].includes(event.key)) return
            if (state.inputState.operator || state.inputState.keyBuffer.some(key => ['f', 'F', 't', 'T', 'r'].includes(key))) return
            const name = state.inputState.registerName
            if (name && !['"', '+', '*'].includes(name)) return
            const register = Vim.getRegisterController().getRegister()
            const local = register.toString()
            if ((this.localPreferred || local !== this.lastRegister) && !name) {
                this.localPreferred = true
                this.lastRegister = local
                return
            }
            if (!window.webkit?.messageHandlers.notes && !navigator.clipboard?.readText) {
                showHint('Use ⌘V to paste from another app.')
                return
            }
            event.preventDefault()
            event.stopImmediatePropagation()
            if (this.pending) return
            this.pending = true
            const before = this.view.state
            const unchanged = () => !this.destroyed && this.view.state.doc === before.doc && this.view.state.selection.eq(before.selection) && getCM(this.view) === cm
            void readClipboard().then(text => {
                if (!unchanged()) {
                    showHint('Cursor moved while reading clipboard. Press p again.')
                    return
                }
                if (text) {
                    const target = Vim.getRegisterController().getRegister(name || undefined)
                    // Preserve linewise/blockwise metadata for an identical internal yank.
                    if (target.toString() !== text) target.setText(text, text.endsWith('\n'), false)
                }
                this.lastRegister = register.toString()
                showHint('')
                Vim.handleKey(cm, event.key, 'clipboard')
            }).catch(() => {
                showHint('Clipboard access unavailable. Use ⌘V for external text.')
                if (unchanged()) Vim.handleKey(cm, event.key, 'clipboard')
            }).finally(() => { this.pending = false })
        }
        destroy() {
            this.destroyed = true
            if (this.registers.pushText === this.pushText) this.registers.pushText = this.originalPushText
            this.view.dom.removeEventListener('keydown', this.keydown, true)
            this.view.dom.removeEventListener('focusin', this.focus)
        }
    }))
}
