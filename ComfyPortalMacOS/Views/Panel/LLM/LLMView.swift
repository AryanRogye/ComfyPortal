//
//  LLMView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import Defaults
import SwiftUI
import WebKit

struct LLMView: View {

    @Default(.enableLLMProvider)
    private var enableLLMProvider

    @Default(.llmProvider)
    private var llmProvider

    var body: some View {
        if enableLLMProvider, let provider = llmProvider {
            if provider == .codex {
                AIChatView()
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    LLMWebView(website: provider.website)
                }
            }
        }
    }
}

private struct LLMWebView: NSViewRepresentable {

    let string: String

    init(
        website string: String
    ) {
        self.string = string
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []

        config.websiteDataStore = WKWebsiteDataStore.default()

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.allowsBackForwardNavigationGestures = false

        wv.layer?.isOpaque = true
        wv.layer?.drawsAsynchronously = true
        wv.layer?.shouldRasterize = false

        switch UserSearchResolver.resolve(string, searchEngine: .google) {
        case .empty:
            break
        case .search(_, url: let url):
            wv.load(url)
        case .url(let url):
            wv.load(url)
        }
#if DEBUG
        wv.isInspectable = true
#endif
        return wv
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        nsView.configuration.userContentController
            .removeScriptMessageHandler(forName: "notes")

        nsView.navigationDelegate = nil
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
