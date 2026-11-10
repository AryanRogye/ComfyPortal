//
//  WebNotesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

import SwiftUI
import WebKit

protocol NotesController: AnyObject {
    func requestSave() async throws
}

private enum NotesSaveError: LocalizedError {
    case editorUnavailable
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .editorUnavailable:
            "The note editor is unavailable. Your changes have not been saved."
        case .writeFailed:
            "Could not save the note. Your changes are still open."
        }
    }
}

struct WebNotesView: NSViewRepresentable {

    let htmlUrl: URL
    var userNote: UserNote
    let onSave: (UserNote) -> Bool
    let onSaveFailure: () -> Void
    let onReady: (NotesController) -> Void

    init?(
        userNote: UserNote,
        onSave: @escaping (UserNote) -> Bool,
        onSaveFailure: @escaping () -> Void,
        onReady: @escaping (NotesController) -> Void
    ) {
        guard let url = Bundle.main.url(
            forResource: "index",
            withExtension: "html",
            subdirectory: "NotesEditorDist"
        ) else {
            return nil
        }
        self.htmlUrl = url
        self.userNote = userNote
        self.onSave = onSave
        self.onSaveFailure = onSaveFailure
        self.onReady = onReady
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    private func getScript() -> WebViewScriptMessageHandler.Script {
        return WebViewScriptMessageHandler.Script(
            name: "notes",
            javascriptIdentifier: "action",
            identifierBodyKey: "content",
            actions: [
                .init(
                    name: "ready",
                    action: { (webView: WKWebView, _: String) in
                        webView.callAsyncJavaScript(
                            "window.dispatchEvent(new CustomEvent('loadNote', { detail: { content } }))",
                            arguments: ["content": userNote.content],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                ),
                .init(
                    name: "readClipboard",
                    action: { (webView: WKWebView, requestId: String) in
                        let content = NSPasteboard.general.string(forType: .string) ?? ""
                        webView.callAsyncJavaScript(
                            "window.dispatchEvent(new CustomEvent('clipboardRead', { detail: { requestId, content } }))",
                            arguments: ["requestId": requestId, "content": content],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                ),
                .init(
                    name: "save",
                    action: { (webView: WKWebView, body: String) in
                        userNote.content = body
                        if self.onSave(userNote) {
                            webView.callAsyncJavaScript(
                                "window.dispatchEvent(new CustomEvent('noteSaved', { detail: { content } }))",
                                arguments: ["content": body],
                                in: nil,
                                in: .page,
                                completionHandler: nil
                            )
                        } else {
                            self.onSaveFailure()
                        }
                    }
                )
            ]
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        onReady(context.coordinator)
        context.coordinator.onSave = { content in
            userNote.content = content
            return onSave(userNote)
        }
        let config = WKWebViewConfiguration()
        let scriptProxy = WebViewScriptMessageHandler.ScriptMessageProxy(script: getScript())
        scriptProxy.addScript(to: config)
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []

        config.websiteDataStore = WKWebsiteDataStore.default()

        let wv = WKWebView(frame: .zero, configuration: config)
        context.coordinator.assign(wv)
        wv.navigationDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = false

        wv.layer?.isOpaque = true
        wv.layer?.drawsAsynchronously = true
        wv.layer?.shouldRasterize = false
#if DEBUG
        wv.isInspectable = true
#endif
        wv.loadFileURL(
            htmlUrl,
            allowingReadAccessTo: htmlUrl.deletingLastPathComponent()
        )

        return wv
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        nsView.configuration.userContentController
            .removeScriptMessageHandler(forName: "notes")

        coordinator.webView = nil

        nsView.navigationDelegate = nil
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate, NotesController {

        var webView: WKWebView?
        var onSave: ((String) -> Bool)?

        public func assign(
            _ webView: WKWebView,
        ) {
            self.webView = webView
        }

        public func requestSave() async throws {
            guard let webView, let onSave else { throw NotesSaveError.editorUnavailable }
            let result = try await webView.evaluateJavaScript("""
                (() => {
                    const detail = { content: null };
                    window.dispatchEvent(new CustomEvent('requestSave', { detail }));
                    return detail.content;
                })()
                """
            )
            guard let content = result as? String else { throw NotesSaveError.editorUnavailable }
            guard onSave(content) else { throw NotesSaveError.writeFailed }
        }
    }
}
