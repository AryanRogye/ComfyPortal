//
//  NotesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI
import WebKit

struct NotesView: View {
    var body: some View {
        VStack {
            if let v = WebNotesView() {
                v
            } else {
                Text("Cant Load Notes View")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
#if DEBUG
        wv.isInspectable = true
#endif
        wv.loadFileURL(
            htmlUrl,
            allowingReadAccessTo: htmlUrl.deletingLastPathComponent()
        )
        return wv
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {

    }
}
