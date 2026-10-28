//
//  OutlookController.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/30/26.
//

#if os(macOS)
import Foundation
import WebKit

struct ResultResponse: Codable {
    let list: String
    let senderEmail: String
}

@Observable
@MainActor
final class OutlookController {

    var mailList: [Int: ResultResponse] = [:]
    var isLoadingMailList = false
    var maxCount = 20

    private enum OutlookControllerError: LocalizedError {
        case cantGetNumberOfMailsToday

        var errorDescription: String? {
            switch self {
            case .cantGetNumberOfMailsToday:
                "Cant Get Number of Mails From Today List"
            }
        }
    }

    public func getMailList(tab: WebViewModel) async throws {
        isLoadingMailList = true
        defer { isLoadingMailList = false }

        _ = try await tab.webView?.evaluateJavaScript("""
        window.collectedMailIds = new Set();
        window.pendingMailId = null;
        """)

        var currentCount = 1
        var emptyPasses = 0

        while (currentCount <= maxCount) {
            do {
                let result = try await tab.webView?.evaluateJavaScript(
                    "openNextMail()"
                )

                guard let dict = result as? [String: Any] else {
                    emptyPasses += 1
                    if emptyPasses >= 5 { break }

                    _ = try await tab.webView?.evaluateJavaScript(
                        #"scrollMailList("down")"#
                    )

                    try await Task.sleep(for: .milliseconds(500))
                    continue
                }
                emptyPasses = 0

                let senderEmail = dict["senderEmail"] as? String ?? ""

                /// Let Outlook load after clicking.
                try await Task.sleep(for: .seconds(1.5))

                if let body = try await tab.webView?.evaluateJavaScript(
                    "readMail()"
                ) as? String {
                    let cleanedBody = body
                        .replacing(/[\u{E000}-\u{F8FF}]/, with: "")
                        .replacing(/\n{2,}/, with: "\n")

                    mailList[currentCount] = .init(list: cleanedBody, senderEmail: senderEmail)

                    try await tab.webView?.evaluateJavaScript("markMailCollected()")
                    currentCount += 1
                    continue
                }
                break
            } catch is CancellationError {
                break
            } catch {
                print("Reading mail \(currentCount) failed:", error)
                break
            }
        }
    }

}
#endif
