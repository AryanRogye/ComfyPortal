import type {} from 'remark-parse'
import Markdown from 'react-markdown'
import remarkGfm from 'remark-gfm'
import type { Processor } from 'unified'

// Match the editor's notes dialect: indentation means nested prose, while
// explicit backtick/tilde fences are used for code blocks.
function notesMarkdown(this: Processor) {
    const extensions = this.data('micromarkExtensions') ?? []
    extensions.push({ disable: { null: ['codeIndented'] } })
    this.data('micromarkExtensions', extensions)
}

export function MarkdownPreview({ content }: { content: string }) {
    return <article className="markdown-preview" aria-label="Markdown preview" tabIndex={0}>
        {content ? <Markdown remarkPlugins={[notesMarkdown, remarkGfm]} components={{
            a: ({ children, href, title }) => <a href={href} title={title} target="_blank" rel="noopener noreferrer">{children}</a>,
        }}>{content}</Markdown> : <p className="preview-empty">Your note is empty. Switch to Edit to start writing.</p>}
    </article>
}
