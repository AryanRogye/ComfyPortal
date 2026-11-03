//
//  OutlookControllerView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//


#if canImport(FoundationModels)
import FoundationModels
import SwiftUI
import WebKit

@available(macOS 26.0, *)
struct OutlookControllerView: View {

    let tab: WebViewModel

    @State private var controller = OutlookController()

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var isUsingAI: Bool = false

    @State private var session: LanguageModelSession?
    @State private var summary: String?

    var body: some View {
        HSplitView {
            EmailView(mailList: controller.mailList)
            Form {
                Button("Ask AI") { askAI() }
                    .disabled(controller.isLoadingMailList || isUsingAI)

                if let summary {
                    Text(summary)
                        .textSelection(.enabled)
                }
            }
            .formStyle(.grouped)
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                AsyncButton(
                    shouldDisable: $controller.isLoadingMailList,
                    error: $error,
                    showError: $showError
                ) {
                    try await controller.getMailList(tab: tab)
                } label: {
                    Image(systemName: "mail.and.text.magnifyingglass")
                }
                .disabled(controller.isLoadingMailList || isUsingAI)
            }
        }
    }

    private func askAI() {

        var emails: String = ""

        for (num, mail) in controller.mailList.sorted(by: { $0.key < $1.key }).reversed() {
            emails += "Email: \(num)\n"
            emails += "From: \(mail.senderEmail)\n"
            emails += mail.list + "\n"
            emails += "\n\n"
        }

        let prompt = """
        Please summarize the user's emails. Provide a numbered bullet point for each email, starting with Email 1, Email 2, and so on 
        
        \(emails)
        """

        session = LanguageModelSession()
        guard let session else { return }

        self.summary = nil

        let stream = session.streamResponse(to: prompt)

        Task {
            isUsingAI = true
            defer { isUsingAI = false }
            do {
                for try await summary in stream {

                    let accumulatedText = summary.content
                    await MainActor.run {
                        self.summary = accumulatedText
                    }
                }
            } catch {

            }
        }
    }
}
#endif
