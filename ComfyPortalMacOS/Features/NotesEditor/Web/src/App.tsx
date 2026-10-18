import { useRef, useState } from 'react'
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

    const codeRef = useRef("")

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

    return (
        <div style={{ width: '100vw', height: '100vh' }}>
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
