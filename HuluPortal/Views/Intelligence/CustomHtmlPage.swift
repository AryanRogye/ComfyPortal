//
//  CustomHtmlPage.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI
import WebKit

struct CustomHtmlPage: View {

    @ObservedObject var currentTab: WebViewModel
    @Binding var consoleContent: [String]

    var body: some View {
        VStack {
            Button("Load Html With push-notification.js") {
                loadHTMLWithPushNotification()
            }
            .buttonStyle(.borderedProminent)
        }
    }

    public func loadHTMLWithPushNotification() {
        let htmlString = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset="UTF-8">
            <title>Content Blocker Test</title>
        </head>
        
        <body>
            <h1>Network Filtering Test</h1>
        
            <p id="status">
                push-notification.js was BLOCKED
            </p>
        
            <script src="push-notification.js"></script>
        </body>
        </html>
        """
        let baseURL = Bundle.main.resourceURL
        currentTab.webView.loadHTMLString(htmlString, baseURL: baseURL)
    }
}
