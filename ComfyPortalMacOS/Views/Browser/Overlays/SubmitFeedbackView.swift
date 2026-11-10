//
//  SubmitFeedbackView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/5/26.
//

import SwiftUI
import WebKit

struct SubmitFeedbackView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var feedbackType: FeedbackType = .bug
    @State private var feedbackDescription: String = ""
    @State private var feedbackText: String = ""
    @State private var isSubmitting: Bool = false

    @State private var safariURL: URL?
    @State private var showSafari: Bool = false

    @FocusState private var feedBackInFocus: Bool

    enum FeedbackType: String, CaseIterable {
        case bug = "Bug Report"
        case feature = "Feature Request"
        case general = "General Feedback"

        var icon: String {
            switch self {
            case .bug: return "exclamationmark.triangle"
            case .feature: return "lightbulb"
            case .general: return "bubble.left.and.bubble.right"
            }
        }
    }

    private var placeholderText: String {
        switch feedbackType {
        case .bug:
            return "Please describe the bug, including steps to reproduce it..."
        case .feature:
            return "Describe the feature you'd like to see added..."
        case .general:
            return "Share your thoughts, suggestions, or feedback..."
        }
    }

    var body: some View {
        if showSafari, let url = safariURL {
            SafariView(url: url)
        } else {
            Form {
                feedbackTypeView

                TextField("Description", text: $feedbackDescription)

                Section(header: Text("Feedback")) {
                    TextEditor(text: $feedbackText)
                        .scrollContentBackground(.hidden)
                        .focused($feedBackInFocus)
                        .frame(height: 200)
                        .padding()
                        .background(.clear, in: .rect(cornerRadius: 16))
                        .overlay{
                            if !feedBackInFocus {
                                Text(placeholderText)
                                    .foregroundColor(.secondary)
                                    .padding()
                                    .opacity(feedbackText.isEmpty ? 1 : 0)
                                    .onTapGesture {
                                        feedBackInFocus = true
                                    }
                            }
                        }
                }

                Section {
                    Button(action: {
                        let encodedLabel = feedbackType.rawValue.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "feedback"
                        let encodedTitle = feedbackDescription.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Feedback"

                        // Replace this part:
                        let deviceInfo = """
                    Device Info:
                    - macOS Version: \(ProcessInfo.processInfo.operatingSystemVersionString)
                    - App Version: \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown")
                    - Device: \(getMacModel())

                    ---

                    \(feedbackText)
                    """
                        let encodedBody = deviceInfo.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

                        let urlString = "https://github.com/AryanRogye/ComfyPortalPublic/issues/new?labels=\(encodedLabel)&title=\(encodedTitle)&body=\(encodedBody)"

                        safariURL = URL(string: urlString)
                        showSafari = true
                    }) {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("Submit Feedback")
                                .foregroundColor(.blue)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(feedbackDescription.isEmpty || feedbackText.isEmpty)
                }

                Section(footer: Text("You’ll be redirected to GitHub Issues to finish submitting feedback. A GitHub account is required to post. Sorry for any inconvenience!")) {
                }
                .navigationTitle("Submit Feedback")
            }
            .formStyle(.grouped)
        }
    }

    private var feedbackTypeView: some View {
        List {
            Picker("Type", selection: $feedbackType) {
                ForEach(FeedbackType.allCases, id: \.self) { type in
                    Label(type.rawValue, systemImage: type.icon)
                        .tag(type)
                }
            }
        }
    }

    func getMacModel() -> String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)

        guard size > 0 else { return "Unknown" }

        var model = [CChar](repeating: 0, count: size)
        sysctlbyname("hw.model", &model, &size, nil, 0)

        return String(cString: model)
    }
}

struct SafariView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore.default()
        let v = WKWebView(frame: .zero, configuration: config)
        v.load(url)
        return v
    }

    func updateNSView(_ nsView: NSViewType, context: Context) {}
}


#Preview("FeedBackView") {
    SubmitFeedbackView()
}

