//
//  HoverTabInfoView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/12/26.
//

import SwiftUI
import WebKit

struct HoverTabInfoView: View {

    let info: HoverTabInfo
    @State private var image: NSImage?

    private var title: String {
        let t = info.tab.webViewModel.pageTitle
        return t.isEmpty ? "Untitled" : t
    }

    private var host: String? {
        info.tab.webViewModel.webView?.url?.host()?
            .replacingOccurrences(of: "www.", with: "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.white.opacity(0.06)                 // placeholder, reserves space
                .aspectRatio(16 / 10, contentMode: .fit)
                .overlay {
                    if let image {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    }
                }
                .clipShape(.rect(cornerRadius: 14))   // 22 outer - 8 padding

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)

                if let host {
                    Text(host)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                if let pid = info.tab.webViewModel.pid {
                    stat("PID", "\(pid)")
                }

                if let memory = info.tab.webViewModel.memory {
                    stat("Memory", String(format: "%.2f GB", memory))
                }

                if let cpu = info.tab.webViewModel.cpu {
                    stat("CPU", String(format: "%.1f%%", cpu))
                }

                if let threadCount = info.tab.webViewModel.threadCount {
                    stat("Threads", "\(threadCount)")
                }

                if let debugTextCall = info.tab.webViewModel.debugTextCall {
                    stat("Debug Call", debugTextCall)
                }
            }
            .font(.system(size: 10, design: .monospaced))
            .foregroundStyle(.white.opacity(0.5))
            .padding(.horizontal, 4)
            .padding(.bottom, 4)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(.black, in: .rect(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(.white.opacity(0.1), lineWidth: 1)
        }
        .task {
            let config = WKSnapshotConfiguration()
            config.snapshotWidth = 520   // 2x for retina

            if let snap = try? await info.tab.webViewModel.webView?.takeSnapshot(configuration: config) {
                withAnimation(.easeOut(duration: 0.2)) { image = snap }
            }
        }
    }

    @ViewBuilder
    private func stat(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .foregroundStyle(.white.opacity(0.35))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 12)

            Text(value)
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}
