//
//  WebViewScriptMessageHandler.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/17/26.
//

import WebKit

enum WebViewScriptMessageHandler {

    public final class Keys {
        let keys: [Key]

        init(keys: [Key]) {
            self.keys = keys
        }
    }

    public final class Key {

        struct MessageHandler {
            let name: String
            let action: (WKWebView, String) -> Void
        }

        let name: String
        let javascriptIdentifier: String
        let identifierBodyKey: String
        let actions: [MessageHandler]

        init(
            name: String,
            javascriptIdentifier: String,
            identifierBodyKey: String,
            actions: [MessageHandler]
        ) {
            self.name = name
            self.javascriptIdentifier = javascriptIdentifier
            self.identifierBodyKey = identifierBodyKey
            self.actions = actions
        }
    }

    final class WebScriptMessageHandler: NSObject, WKScriptMessageHandler {

        let keys: [Key]
        weak var webView: WKWebView?

        init(keys: [Key]) {
            self.keys = keys
        }

        public func assignWebView(_ webView: WKWebView) {
            self.webView = webView
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let webView else { return }
            guard let key = keys.first(where: { $0.name == message.name }) else { return }

            guard let data = message.body as? [String: Any],
                  let action = data[key.javascriptIdentifier] as? String,
                  let body = data[key.identifierBodyKey] as? String
            else {
                return
            }

            guard let message = key.actions.first(where: { $0.name == action }) else { return }
            message.action(webView, body)
        }
    }
}

extension WebViewScriptMessageHandler {
    static subscript(_ keys: WebViewScriptMessageHandler.Keys) -> [WebViewScriptMessageHandler.Key] {
        return keys.keys
    }
}
