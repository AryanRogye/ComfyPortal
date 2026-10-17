import { useState } from 'react'
import Editor from '@monaco-editor/react'
import './App.css'
import { useEffect } from 'react'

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

    useEffect(() => {
        window.webkit?.messageHandlers.notes.postMessage({
            action: 'ready',
            content: 'ready'
        })
    }, [])

    useEffect(() => {
        const handler = (event: Event) => {
            const customEvent = event as CustomEvent<{ content: string }>
            setCode(customEvent.detail.content)
        }
        window.addEventListener('loadNote', handler)

        return () => {
            window.removeEventListener('loadNote', handler)
        }
    }, [])

    return (
        <div style={{ width: '100vw', height: '100vh' }}>
            <Editor
                height="100%"
                language="markdown"
                theme="vs"
                value={code}
                onChange={(value) => setCode(value ?? '')}
                 onMount={(editor, monaco) => {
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
    )
}

export default App
