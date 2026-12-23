//
//  NotesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI
import AppKit
import WebKit

struct NotesView: View {

    @Bindable var notesManager: NotesManager
    @Bindable var vm = NotesViewModel()
    var isPrivate = false
    @State private var selectedNote: UserNote?
    @State private var isCreating = false

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var deleteNote: UserNote?
    @State private var showDeletePrompt: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            NotesHeader(
                isCreating: $isCreating,
                selectedNote: $selectedNote,
                vm: vm
            )
            .padding(.horizontal, 20)
            .padding(.vertical, 18)

            /// An open note is one sheet of paper, so only the list gets a line under the header.
            if selectedNote == nil {
                divider
            }

            if let selectedNote {
                notesView(selectedNote: selectedNote)
            } else {
                NotesListsView(
                    notesManager: notesManager,
                    isCreating: $isCreating,
                    onSelect: { note in
                        self.selectedNote = note
                    },
                    onDelete: { note in
                        self.deleteNote = note
                        self.showDeletePrompt = true
                    }
                )
                .alert("Delete Note?", isPresented: $showDeletePrompt) {
                    Button("Cancel", role: .cancel) {
                        deleteNote = nil
                    }

                    Button("Delete", role: .destructive) {
                        guard let note = deleteNote else { return }

                        do {
                            try notesManager.deleteNote(note: note)
                        } catch {
                            self.error = error.localizedDescription
                            self.showError = true
                        }

                        deleteNote = nil
                    }
                } message: {
                    Text("Are you sure you want to delete this note? This action cannot be undone.")
                }
                .alert(isPresented: $showError) {
                    Alert(
                        title: Text("Error"),
                        message: Text("\(error, default: "Unknown Error")")
                    )
                }
            }
        }
        .background {
            WindowBackgroundView(isPrivate: isPrivate)
        }
    }

    // MARK: - Dividier
    private var divider: some View {
        Rectangle()
            .fill(.gray.opacity(0.3))
            .frame(maxWidth: .infinity)
            .frame(height: 1)
    }

    @ViewBuilder
    private func notesView(selectedNote: UserNote) -> some View {
        Group {
            if let v = WebNotesView(
                userNote: selectedNote,
                onSave: { userNote in
                    self.notesManager.updateUserNote(note: userNote)
                },
                onSaveFailure: {
                    self.error = "Could not save the note. Your changes are still open."
                    self.showError = true
                },
                onReady: { controller in
                    vm.notesController = controller
                }
            ) {
                v
            } else {
                Text("Cant Load Notes View")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert(isPresented: $showError) {
            Alert(title: Text("Save Failed"), message: Text(error ?? "Could not save the note."))
        }
    }
}

private struct WebNotesView: NSViewRepresentable {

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
                    name: "writeClipboard",
                    action: { (webView: WKWebView, content: String) in
                        guard webView.url?.standardizedFileURL == htmlUrl.standardizedFileURL else { return }
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        pasteboard.setString(content, forType: .string)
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

        /// Stops WebKit from painting its own background, so the blur in `NotesView` shows through.
        wv.setValue(false, forKey: "drawsBackground")
        wv.layer?.isOpaque = false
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

#Preview {
    NotesView(notesManager: NotesManager())
}
