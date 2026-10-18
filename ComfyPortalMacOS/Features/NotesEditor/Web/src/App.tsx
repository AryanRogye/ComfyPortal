import { useEffect, useRef, useState } from 'react'
import Editor from '@monaco-editor/react'
import { initVimMode } from 'monaco-vim'
import type { editor } from 'monaco-editor'

declare global {
    interface Window {
        webkit?: {
            messageHandlers: {
                notes: {
                    postMessage: (message: {
                        action: string
                        content: string
                    }) => void
                }
            }
        }
    }
}

function App() {
    const [code, setCode] = useState<string>("")
    const [vimEnabled, setVimEnabled] = useState(false)

    const editorRef = useRef<editor.IStandaloneCodeEditor | null>(null)
    const vimRef = useRef<ReturnType<typeof initVimMode> | null>(null)
    const codeRef = useRef("")
    const vimStatusRef = useRef<HTMLDivElement>(null)

    useEffect(() => {
        const loadHandler = (event: Event) => {
            const customEvent = event as CustomEvent<{ content: string }>
            const content = customEvent.detail.content

            codeRef.current = content
            setCode(content)
        }
        const requestSaveHandler = () => {
            window.webkit?.messageHandlers.notes.postMessage({
                action: 'save',
                content: codeRef.current
            })
        }
        window.addEventListener('loadNote', loadHandler)
        window.addEventListener('requestSave', requestSaveHandler)

        window.webkit?.messageHandlers.notes.postMessage({
            action: 'ready',
            content: 'ready'
        })

        return () => {
            window.removeEventListener('loadNote', loadHandler)
            window.removeEventListener('requestSave', requestSaveHandler)
        }
    }, [])

    useEffect(() => {
        const editor = editorRef.current
        if (!editor) return

        if (vimEnabled) {
            vimRef.current = initVimMode(editor, vimStatusRef.current)
        } else {
            vimRef.current?.dispose()
            vimRef.current = null
        }

        return () => {
            vimRef.current?.dispose()
            vimRef.current = null
        }
    }, [vimEnabled])

    return (
        <div style={{
            width: '100vw',
            height: '100vh',
            display: 'flex',
            flexDirection: 'column'
        }}>
            <div style={{
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'flex-end',
                padding: '6px 12px',
                borderBottom: '1px solid #ddd'
            }}>
                <label style={{
                    display: 'flex',
                    alignItems: 'center',
                    gap: 8,
                    fontSize: 12,
                    cursor: 'pointer'
                }}>
                    <input
                        type="checkbox"
                        checked={vimEnabled}
                        onChange={(e) => setVimEnabled(e.target.checked)}
                    />
                    Vim Mode
                </label>
            </div>
            <div style={{ flex: 1, minHeight: 0 }}>
                <Editor
                    height="100%"
                    language="markdown"
                    theme="vs"
                    value={code}
                    onChange={(value) => {
                        const updatedCode = value ?? ''
                        codeRef.current = updatedCode
                        setCode(updatedCode)
                    }}
                    onMount={(editor, monaco) => {
                        editorRef.current = editor

                        editor.addCommand(
                            monaco.KeyMod.CtrlCmd | monaco.KeyCode.KeyS,
                            () => {
                                const content = editor.getValue()

                                window.webkit?.messageHandlers.notes.postMessage({
                                    action: 'save',
                                    content
                                })
                            }
                        )


                        if (vimEnabled) {
                            vimRef.current = initVimMode(editor, vimStatusRef.current)
                        }
                    }}
                    options={{
                        minimap: { enabled: false },
                        lineNumbers: 'off',
                        glyphMargin: false,
                        folding: false,
                        wordWrap: 'on',
                        scrollBeyondLastLine: false,
                        quickSuggestions: false,
                        suggestOnTriggerCharacters: false,
                        parameterHints: { enabled: false },
                        occurrencesHighlight: 'off',
                        selectionHighlight: false,
                        renderLineHighlight: 'none',
                        overviewRulerLanes: 0,
                        hideCursorInOverviewRuler: true,
                        fontSize: 15,
                        padding: { top: 16, bottom: 16 },
                    }}
                />
            </div>

            <div
                ref={vimStatusRef}
                style={{
                    display: vimEnabled ? 'block' : 'none',
                    height: vimEnabled ? 24 : 0,
                    padding: vimEnabled ? '4px 12px' : 0,
                    fontFamily: 'monospace',
                    fontSize: 12
                }}
            />
        </div>
    )
}

export default App
