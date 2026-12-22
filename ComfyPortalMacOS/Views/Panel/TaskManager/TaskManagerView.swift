//
//  TaskManagerView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import SwiftUI

struct TaskManagerView: View {

    @Bindable var tabManager: TabManager
    let faviconService: FaviconService

    /// Every page in the window: regular tabs, pinned tabs, then the second half of split tabs.
    private var pages: [WebViewModel] {
        tabManager.tabs.map(\.webViewModel)
        + tabManager.pinnedTabs.map(\.webViewModel)
        + tabManager.tabs.compactMap { $0.split?.webViewModel }
    }

    var body: some View {
        /// Only reads `pid` and `isFrozen` here. CPU and memory are read inside each row,
        /// so a new reading redraws that one row and not the whole list.
        let running = pages.filter { !$0.isSleeping }
        let sleeping = pages.filter(\.isSleeping)

        VStack(alignment: .leading, spacing: 0) {
            Text("Profiler")
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 20)
                .padding(.vertical, 18)

            Divider()

            ScrollView {
                /// Lazy, so only the rows on screen are built.
                LazyVStack(alignment: .leading, spacing: 2) {
                    if !running.isEmpty {
                        HStack(spacing: 0) {
                            Text("Running")
                            Spacer()
                            Text("CPU")
                                .frame(width: TaskManagerRow.cpuWidth, alignment: .trailing)
                            Text("Memory")
                                .frame(width: TaskManagerRow.memoryWidth, alignment: .trailing)
                        }
                        .taskManagerSectionHeader()

                        ForEach(running, id: \.id) { page in
                            TaskManagerRow(page: page, faviconService: faviconService)
                        }
                    }

                    if !sleeping.isEmpty {
                        Text("Sleeping")
                            .taskManagerSectionHeader()

                        ForEach(sleeping, id: \.id) { page in
                            TaskManagerRow(page: page, faviconService: faviconService)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            WindowBackgroundView(isPrivate: tabManager.activeRawTab?.isPrivate == true)
        }
    }
}

// MARK: - Row
/// One page. Running pages show their numbers, sleeping pages only show their name.
private struct TaskManagerRow: View {

    static let cpuWidth: CGFloat = 60
    static let memoryWidth: CGFloat = 76

    let page: WebViewModel
    let faviconService: FaviconService

    /// Read from the page, not passed in. The lazy list can keep a row it already built when
    /// its page moves between Running and Sleeping, so a passed-in value would go stale.
    private var isSleeping: Bool { page.isSleeping }

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 0) {
            icon
                .frame(width: 18, height: 18)
                .padding(.trailing, 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(page.pageTitle.isEmpty ? "Untitled" : page.pageTitle)
                    .font(.system(size: 13, weight: isSleeping ? .regular : .medium))
                    .foregroundStyle(isSleeping ? .secondary : .primary)

                if !isSleeping, let pid = page.pid {
                    /// String(pid) keeps SwiftUI from adding commas, e.g. 56,601.
                    Text("PID \(String(pid))" + (page.threadCount.map { " \u{00B7} \($0) threads" } ?? ""))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)

            Spacer(minLength: 12)

            if !isSleeping {
                Text(page.cpu.map { String(format: "%.1f%%", $0) } ?? "-")
                    .frame(width: Self.cpuWidth, alignment: .trailing)
                Text(page.memory.map(memoryLabel) ?? "-")
                    .frame(width: Self.memoryWidth, alignment: .trailing)
            }
        }
        .font(.system(size: 12).monospacedDigit())
        .padding(.horizontal, 10)
        .padding(.vertical, isSleeping ? 6 : 8)
        .background {
            if isHovering {
                RoundedRectangle(cornerRadius: 8).fill(.quaternary)
            }
        }
        .contentShape(.rect)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
    }

    /// Private pages never look up a favicon, same as in the tab bar.
    @ViewBuilder
    private var icon: some View {
        if !page.isPrivate,
           let favicon = faviconService.favicon(for: page.currentURL, declaredAt: page.faviconURL) {
            Image(nsImage: favicon)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 4))
                .opacity(isSleeping ? 0.5 : 1)
        } else {
            Image(systemName: "globe")
                .foregroundStyle(.secondary)
        }
    }

    /// `WebViewModel.memory` is in GB.
    ///
    /// memoryLabel(0.412) == "412 MB"
    /// memoryLabel(1.25) == "1.25 GB"
    private func memoryLabel(_ gigabytes: Double) -> String {
        gigabytes < 1
        ? String(format: "%.0f MB", gigabytes * 1000)
        : String(format: "%.2f GB", gigabytes)
    }
}

private extension WebViewModel {
    /// Frozen, or has no web process at all (never opened, or hibernated).
    var isSleeping: Bool { pid == nil || isFrozen }
}

private extension View {
    func taskManagerSectionHeader() -> some View {
        self
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 16)
            .padding(.bottom, 4)
    }
}
