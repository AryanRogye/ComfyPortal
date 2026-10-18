//
//  WebViewScriptMessageHandler.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/17/26.
//

import WebKit

public enum WebViewScriptMessageHandler {

    /// Function Talks to a Web Page We Have
    /// Example on typescript side:
    /// ```typescript
    /// declare global {
    ///     interface Window {
    ///         webkit?: {
    ///             messageHandlers: {
    ///                 notes: {
    ///                     postMessage: (message: {
    ///                         action: string
    ///                         content: string
    ///                     }) => void
    ///                 }
    ///             }
    ///         }
    ///     }
    /// }
    ///
    /// The Area in Which we do:
    /// `name`: Name of the script for example in our sample it would be "notes"
    /// `javascriptIdentifier`: our case it means "action"
    /// `identifierBodyKey`: where in the json we get our content in our case it would be "content"
    /// `actions`: we assign every possible action with a completion handler that gets called in that case
    ///
    ///
    ///
    public final class Script {

        public struct MessageHandler {
            let name: String
            let action: (WKWebView, Data) throws -> Void

            public init<T: Codable>(name: String, action: @escaping (WKWebView, T) throws -> Void) {
                self.name = name
                self.action = { webView, data in
                    let decoded = try JSONDecoder().decode(T.self, from: data)
                    try action(webView, decoded)
                }
            }
        }

        let name: String
        let javascriptIdentifier: String
        let identifierBodyKey: String
        let actions: [MessageHandler]

        public init(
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

    public final class ScriptMessageProxy: NSObject, WKScriptMessageHandler {

        public let script: Script

        public init(script: Script) {
            self.script = script
        }

        public func addScript(to config: WKWebViewConfiguration) {
            /// remove script in case of re-adding it
            config.userContentController.removeScriptMessageHandler(forName: script.name)
            /// adding script now
            config.userContentController.add(
                self,
                name: script.name
            )
        }

        public func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let webView = message.webView else { return }
            guard script.name == message.name else { return }

            guard let data = message.body as? [String: Any],
                  let action = data[script.javascriptIdentifier] as? String,
                  let body = data[script.identifierBodyKey]
            else {
                return
            }

            guard let key = script.actions.first(where: { $0.name == action }) else { return }

            guard let jsonData = try? JSONSerialization.data(
                withJSONObject: body,
                options: [.fragmentsAllowed]
            ) else {
                return
            }


            do {
                try key.action(webView, jsonData)
            } catch {
                print("JavaScript message handling failed:", error)
            }
        }
    }
}

public extension WebViewScriptMessageHandler {
    static subscript(_ script: WebViewScriptMessageHandler.Script) -> WebViewScriptMessageHandler.Script {
        return script
    }
}
