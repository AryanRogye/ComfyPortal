//
//  ExtractedMail.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/10/26.
//

import SwiftUI
import WebKit

private struct ExtractedMail: Identifiable {
    let id = UUID()
    let sender: String
    let subject: String
    let date: String
    let preview: String
}

private enum MailFolder: String, CaseIterable, Identifiable {
    case inbox = "Inbox"
    case sentItems = "Sent Items"

    var id: String { rawValue }
}

struct MailExtractorPanel: View {
    @Bindable var currentTab: WebViewModel

    @State private var folder: MailFolder = .inbox
    @State private var messageLimit = 10
    @State private var includePreview = true
    @State private var step = 1
    @State private var messages: [ExtractedMail] = []
    @State private var status: String?
    @State private var isExtracting = false

    private let limits = [10, 25, 50]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Outlook mail")
                        .font(.headline)
                    Text("Read-only • Outlook only")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Step \(step) of 3")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Group {
                switch step {
                case 1: scopeStep
                case 2: fieldsStep
                default: reviewStep
                }
            }

            if let status {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if step > 1 {
                    Button("Back") { step -= 1 }
                        .buttonStyle(.bordered)
                }
                Spacer()
                if step < 3 {
                    Button("Continue") { step += 1 }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button {
                        extractMail()
                    } label: {
                        Label(isExtracting ? "Extracting…" : "Extract mail", systemImage: "arrow.down.circle")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isExtracting)
                }
            }

            if !messages.isEmpty {
                Divider()
                Text("Intelligence output")
                    .font(.subheadline.weight(.semibold))
                ForEach(messages) { message in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(message.sender).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text(message.date).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(message.subject).font(.subheadline)
                        if includePreview && !message.preview.isEmpty {
                            Text(message.preview)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.9)
                        }
                    }
                    .padding(10)
                    .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private var scopeStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("1. Choose scope").font(.subheadline.weight(.semibold))
            Picker("Folder", selection: $folder) {
                ForEach(MailFolder.allCases) { folder in
                    Text(folder.rawValue).tag(folder)
                }
            }
            .pickerStyle(.segmented)
            Text("Open the matching Outlook folder first. Outlook will scroll its list temporarily to collect messages.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var fieldsStep: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("2. Choose fields").font(.subheadline.weight(.semibold))
            Picker("Message limit", selection: $messageLimit) {
                ForEach(limits, id: \.self) { limit in Text("Latest \(limit)").tag(limit) }
            }
            Toggle("Include message preview", isOn: $includePreview)
        }
    }

    private var reviewStep: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("3. Review").font(.subheadline.weight(.semibold))
            Label("Outlook only", systemImage: "checkmark.shield")
            Label("Read-only; no messages will be sent or changed", systemImage: "lock")
            Label("Up to \(messageLimit) \(folder.rawValue.lowercased()) messages", systemImage: "line.3.horizontal")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func extractMail() {
        guard let host = currentTab.webView.url?.host?.lowercased(),
              host.contains("outlook") || host.contains("office.com") else {
            status = "Open Outlook in this tab first. For privacy, extraction is disabled on other sites."
            return
        }

        isExtracting = true
        status = nil
        let requestedFolder = folder.rawValue
        let script = """
          const clean = value => (value || '').replace(/\\s+/g, ' ').trim();
          const desiredFolder = \(String(reflecting: requestedFolder));
          const isVisible = node => {
            if (!node) return false;
            const rect = node.getBoundingClientRect();
            const style = getComputedStyle(node);
            return rect.width > 0 && rect.height > 0 &&
              style.display !== 'none' && style.visibility !== 'hidden';
          };
          const currentFolderName = () => clean(
            [...document.querySelectorAll('h1')].find(isVisible)?.innerText || ''
          );
          const originalFolder = currentFolderName();
          if (originalFolder.toLowerCase() !== desiredFolder.toLowerCase()) {
            return {
              messages: [],
              folderError: `Open ${desiredFolder} in Outlook, then try again.`,
              diagnostics: { candidates: 0, visible: 0, scrollable: false, title: document.title || '' }
            };
          }

          const selectors = [
            '[data-convid]',
            '[data-item-id]',
            '[data-testid*="message-list-item" i]',
            '[data-testid*="mail-list-item" i]',
            '[role="main"] [role="option"]',
            '[role="main"] [role="listitem"]',
            '[aria-label*="message" i][role="option"]',
            '[aria-label*="email" i][role="option"]',
            'main main button',
            '[role="main"] [role="main"] button',
            'main [role="main"] button',
            '[role="main"] main button'
          ];

          const getRoots = () => {
            const roots = [];
            const visit = root => {
              if (!root || roots.includes(root)) return;
              roots.push(root);
              root.querySelectorAll?.('*').forEach(element => {
                if (element.shadowRoot) visit(element.shadowRoot);
                if (element.tagName === 'IFRAME') {
                  try { visit(element.contentDocument); } catch (_) {}
                }
              });
            };
            visit(document);
            return roots;
          };

          const findRows = () => {
            const roots = getRoots();
            const semantic = roots.flatMap(root =>
              selectors.flatMap(selector => [...(root.querySelectorAll?.(selector) || [])])
            );
            const geometric = roots.flatMap(root => [...(root.querySelectorAll?.('*') || [])]).filter(node => {
              const rect = node.getBoundingClientRect();
              const lines = (node.innerText || '').split(/\\n+/).map(clean).filter(Boolean);
              return rect.width >= window.innerWidth * 0.62 &&
                rect.height >= 48 && rect.height <= 150 &&
                lines.length >= 2 && lines.length <= 8 &&
                rect.bottom > 0 && rect.top < window.innerHeight &&
                !node.closest('header, nav, [role="banner"], [role="navigation"]');
            });
            const candidates = [...new Set([...semantic, ...geometric])];
            const visible = candidates.filter(node => {
              const rect = node.getBoundingClientRect();
              const style = getComputedStyle(node);
              const text = clean(node.innerText || node.getAttribute('aria-label'));
              const lines = (node.innerText || '').split(/\\n+/).map(clean).filter(Boolean);
              const excluded = /^(folder navigation|activity\\s*feed|search|compose new mail|focused other|filter|account manager)/i.test(text);
              return rect.width > 40 && rect.height > 20 && text.length >= 12 &&
                (!node.matches('button') || lines.length >= 2) &&
                !node.closest('header, nav, [role="banner"], [role="navigation"]') &&
                !excluded && style.display !== 'none' && style.visibility !== 'hidden';
            });
            return visible.filter(node => !visible.some(other => other !== node && node.contains(other)));
          };

          const parseRow = node => {
            const labelled = clean(node.getAttribute('aria-label'));
            const fragments = [
              ...node.querySelectorAll('[data-testid*="sender" i], [data-testid*="subject" i], [title], time, span')
            ].flatMap(element => [clean(element.innerText), clean(element.getAttribute('title'))]);
            const rawLines = (node.innerText || labelled).split(/\\n+/).map(clean);
            const parts = [...new Set([...rawLines, ...fragments, labelled].filter(value => value && value.length < 500))];
            const date = parts.find(value => /\\b(?:today|yesterday|mon|tue|wed|thu|fri|sat|sun|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|\\d{1,2}[:/]\\d{1,2})\\b/i.test(value)) || '';
            const content = parts.filter(value => value !== date && !/^(read|unread|flagged|selected)$/i.test(value));
            return {
              sender: content[0] || 'Unknown sender',
              subject: content[1] || '(No subject)',
              date,
              preview: content.slice(2, 5).join(' ')
            };
          };

          const collected = new Map();
          let rows = findRows();
          let scrollContainer = rows[0]?.parentElement;
          while (scrollContainer && scrollContainer !== document.body &&
                 scrollContainer.scrollHeight <= scrollContainer.clientHeight + 20) {
            scrollContainer = scrollContainer.parentElement;
          }
          if (!scrollContainer || scrollContainer === document.body) {
            scrollContainer = [...document.querySelectorAll('*')].find(node => {
              const style = getComputedStyle(node);
              return node.scrollHeight > node.clientHeight + 100 && /auto|scroll/.test(style.overflowY);
            });
          }

          const originalScrollTop = scrollContainer?.scrollTop || 0;
          let previousScrollTop = -1;
          for (let pass = 0; pass < 40 && collected.size < \(messageLimit); pass += 1) {
            rows = findRows();
            rows.forEach(node => {
              const message = parseRow(node);
              const key = `${message.sender}|${message.subject}|${message.date}`;
              if (message.sender !== 'Unknown sender' && message.subject !== '(No subject)') {
                collected.set(key, message);
              }
            });
            if (!scrollContainer || scrollContainer.scrollTop === previousScrollTop) break;
            previousScrollTop = scrollContainer.scrollTop;
            scrollContainer.scrollTop += Math.max(120, scrollContainer.clientHeight * 0.72);
            await new Promise(resolve => setTimeout(resolve, 180));
          }
          if (scrollContainer) {
            scrollContainer.scrollTop = originalScrollTop;
          }

          return {
            messages: [...collected.values()].slice(0, \(messageLimit)),
            diagnostics: {
              candidates: rows.length,
              visible: rows.length,
              scrollable: Boolean(scrollContainer),
              title: document.title || ''
            }
          };
        """

        Task { @MainActor in
            defer { isExtracting = false }
            do {
                let value = try await currentTab.webView.callAsyncJavaScript(
                    script,
                    arguments: [:],
                    in: nil,
                    contentWorld: .page
                )
                guard let result = value as? [String: Any],
                      let rows = result["messages"] as? [[String: Any]] else {
                    status = "Outlook returned an unexpected page structure."
                    return
                }
                if let folderError = result["folderError"] as? String {
                    status = folderError
                    return
                }
                messages = rows.map {
                    ExtractedMail(
                        sender: $0["sender"] as? String ?? "Unknown sender",
                        subject: $0["subject"] as? String ?? "(No subject)",
                        date: $0["date"] as? String ?? "",
                        preview: $0["preview"] as? String ?? ""
                    )
                }
                if messages.isEmpty {
                    let diagnostics = result["diagnostics"] as? [String: Any]
                    let candidateCount = diagnostics?["candidates"] as? Int ?? 0
                    let visibleCount = diagnostics?["visible"] as? Int ?? 0
                    status = "No message rows found (\(candidateCount) candidates, \(visibleCount) visible). Make sure the \(folder.rawValue) message list—not an opened message—is visible."
                } else {
                    status = "Extracted \(messages.count) \(folder.rawValue.lowercased()) message\(messages.count == 1 ? "" : "s") locally."
                }
            } catch {
                status = "Could not read the Outlook list: \(error.localizedDescription)"
            }
        }
    }
}
