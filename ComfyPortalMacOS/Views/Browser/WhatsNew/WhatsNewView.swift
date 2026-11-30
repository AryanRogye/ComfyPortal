//
//  WhatsNewView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI
import Foundation
import WebKit

struct WhatsNewView: View {

    @Environment(\.colorScheme) private var colorScheme
    let whatsNewManager: WhatsNewManager

    private var newTabBackground: Color {
        Constants.Theme(colorScheme).newTabBackground
    }

    var body: some View {
        newTabBackground
        Group {
            if let release = whatsNewManager.release, let view = WhatsNewWebView(json: release) {
                view
            } else {
                ContentUnavailableView("Release Notes Unavailable", systemImage: "doc.text")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(newTabBackground)
    }
}

private struct WhatsNewWebView: NSViewRepresentable {
    let htmlUrl: URL
    let json: String

    init?(
        json: String
    ) {
        guard let url = Bundle.main.url(
            forResource: "index",
            withExtension: "html",
            subdirectory: "WhatsNewDist"
        ) else {
            return nil
        }
        self.htmlUrl = url
        self.json = json
    }

    /// Matches the bridge in `Features/WhatsNew/Web/src/main.ts`:
    /// the page posts `{ action: "ready", content: "" }` to `whatsNew` once it is listening,
    /// and we answer by dispatching `loadRelease` with the release JSON string.
    private func getScript() -> WebViewScriptMessageHandler.Script {
        return WebViewScriptMessageHandler.Script(
            name: "whatsNew",
            javascriptIdentifier: "action",
            identifierBodyKey: "content",
            actions: [
                .init(
                    name: "ready",
                    action: { (webView: WKWebView, _: String) in
                        webView.callAsyncJavaScript(
                            "window.dispatchEvent(new CustomEvent('loadRelease', { detail: { release } }))",
                            arguments: ["release": json],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                )
            ]
        )
    }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let scriptProxy = WebViewScriptMessageHandler.ScriptMessageProxy(script: getScript())
        scriptProxy.addScript(to: config)
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []

        config.websiteDataStore = WKWebsiteDataStore.default()

        let wv = WKWebView(frame: .zero, configuration: config)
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
            .removeScriptMessageHandler(forName: "whatsNew")

        nsView.navigationDelegate = nil
    }


    func updateNSView(_ nsView: WKWebView, context: Context) {}

}
