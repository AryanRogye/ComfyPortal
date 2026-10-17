//
//  NotesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI
import WebKit

struct NotesView: View {

    @Bindable var notesManager: NotesManager

    var body: some View {
        VStack {
            notesView
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var notesView: some View {
        if let v = WebNotesView() {
            v
        } else {
            Text("Cant Load Notes View")
        }
    }
}

private struct WebNotesView: NSViewRepresentable {

    let htmlUrl: URL

    init?() {
        guard let url = Bundle.main.url(
            forResource: "index",
            withExtension: "html",
            subdirectory: "dist"
        ) else {
            return nil
        }
        htmlUrl = url
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    private func getScriptKeys() -> WebViewScriptMessageHandler.Keys {
        return WebViewScriptMessageHandler.Keys(
            keys: [
                WebViewScriptMessageHandler.Key(
                    name: "notes",
                    javascriptIdentifier: "action",
                    identifierBodyKey: "content",
                    actions: [
                        .init(
                            name: "ready",
                            action: { webView, _ in
                                webView.evaluateJavaScript("""
                                window.dispatchEvent(
                                    new CustomEvent('loadNote', {
                                        detail: { content: 'Hello from Swift!' }
                                    })
                                )
                                """
                                )
                            }
                        ),
                        .init(
                            name: "save",
                            action: { _, body in
                                print("Called Save With: \(body)")
                            }
                        )
                    ]
                )
            ]
        )

    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let scripting = WebViewScriptMessageHandler.WebScriptMessageHandler(keys: getScriptKeys().keys)
        config.userContentController.add(
            scripting,
            name: "notes"
        )
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []

        config.websiteDataStore = WKWebsiteDataStore.default()

        let wv = WKWebView(frame: .zero, configuration: config)
        scripting.assignWebView(wv)
        context.coordinator.assign(wv, scripting)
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

        coordinator.scripting?.webView = nil
        coordinator.scripting = nil
        coordinator.webView = nil

        nsView.navigationDelegate = nil
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate {

        var scripting: WebViewScriptMessageHandler.WebScriptMessageHandler?
        var webView: WKWebView?

        public func assign(
            _ webView: WKWebView,
            _ scripting: WebViewScriptMessageHandler.WebScriptMessageHandler
        ) {
            self.webView = webView
            self.scripting = scripting
        }
    }
}
