//
//  JavascriptRunnerView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/1/26.
//

import SwiftUI
import WebKit

struct JavascriptRunnerView: View {

    @Bindable var tabManager: TabManager

    var target: WebViewModel? {
        tabManager.activeTab
    }
    var isActive: Bool {
        if let target {
            return target.webView != nil
        } else {
            return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let target, isActive {
                JavascriptRunnerEditor(tab: target)
                    .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        /// Without this the text sits on the page's own color, so light mode's dark text
        /// disappears on a dark website.
        .background {
            WindowBackgroundView(isPrivate: target?.isPrivate == true)
        }
    }
}

struct JavascriptRunnerEditor: View {

    @Bindable var tab: WebViewModel
    @State var result: Any? = nil

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var javascriptTask: Task<Void, Never>?

    private var formattedResult: String {
        guard let result else {
            return "No result"
        }

        if result is NSNull {
            return "null"
        }

        if let data = try? JSONSerialization.data(
            withJSONObject: result,
            options: [.prettyPrinted, .fragmentsAllowed, .sortedKeys]
        ),
           let string = String(data: data, encoding: .utf8) {
            return string
        }

        return String(describing: result)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .foregroundStyle(.secondary)

                Text("JavaScript")
                    .font(.headline)

                Spacer()

                Button {
                    runJavascript()
                } label: {
                    Label("Run", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            VSplitView {
                TextEditor(text: $tab.javascript)
                    .font(.system(size: 12, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(minHeight: 120)

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text("OUTPUT")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)

                        Spacer()

                        Button {
                            result = nil
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    Divider()

                    ScrollView {
                        Text(formattedResult)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                            .padding(12)
                    }
                }
                .frame(minHeight: 100)
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text(error ?? "Unknown Error")
            )
        }
        .onDisappear {
            javascriptTask?.cancel()
        }
    }

    private func runJavascript() {
        javascriptTask = Task {
            do {
                result = try await tab.webView?.callAsyncJavaScript(
                    tab.javascript,
                    in: nil,
                    contentWorld: .page
                )
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }
}

#Preview {
    JavascriptRunnerView(tabManager: TabManager())
        .frame(width: 400)
}
