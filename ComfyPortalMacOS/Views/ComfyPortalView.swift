//
//  ComfyPortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import Defaults
import WebKit

struct HoverTabInfo {
    let tab: any Tab
    let point: CGPoint?
}

struct ComfyPortalView: View {
    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var passwordManager: PasswordManager
    @Bindable var faviconService: FaviconService

    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?

    var isShowingAISidebar: Bool {
        if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook"), activeTab.showAISidebar {
            return true
        }
        return false
    }

    var target: any Tab? {
        tabManager.activeRawTab
    }

    @State private var hoverTabInfo: HoverTabInfo? = nil

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                Rectangle()
                    .fill(Color(hex: "#EBEBEB")!)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .if(isShowingAISidebar && target != nil) {
                        $0.shadow(
                            color: .black.opacity(0.22),
                            radius: 12,
                            x: 4
                        )
                    }
                VStack(spacing: 0) {
                    if comfyPortalVM.isTabBarShowing {
                        TabView(
                            tabManager: tabManager,
                            faviconService: faviconService,
                            isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
                            onHoverAreaForTab: { info in
                                hoverTabInfo = info
                            }
                        )
                    }
                    SearchView(
                        tabManager: tabManager,
                        isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
                        searchSuggestions: $searchSuggestions,
                        highlightedSuggestionID: $highlightedSuggestionID,
                        onSelectSuggestion: selectSuggestion
                    )

                    if let activeTab = tabManager.activeTab {
                        BrowserContentView(
                            tabManager: tabManager,
                            passwordManager: passwordManager,
                            tab: activeTab,
                        )
                        .overlay(alignment: .topTrailing) {
                            PasswordPromptView(passwordManager: passwordManager)
                        }
                    } else {
                        Text("No Active Tab")
                    }
                }

                if !searchSuggestions.isEmpty {
                    VStack {
                        /// we use 100 for the length of the tabbar and the searchview
                        Color.clear
                            .frame(height: 100)

                        FloatingOverlayPanel(
                            overlayHeight: min(20 + CGFloat(searchSuggestions.count) * 48, 308)
                        ) {
                            SearchSuggestionsList(
                                faviconService: faviconService,
                                suggestions: searchSuggestions,
                                highlightedID: highlightedSuggestionID
                            ) { suggestion in
                                selectSuggestion(suggestion)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

            }
            .coordinateSpace(name: "browser")
            .overlay(alignment: .topLeading) {
                GeometryReader { geometry in
                    if let hoverTabInfo, let point = hoverTabInfo.point {
                        let width = min(260, max(0, geometry.size.width - 24))
                        HoverTabInfoView(info: hoverTabInfo)
                            .id(hoverTabInfo.tab.id)
                            .frame(width: width)
                            .offset(
                                x: max(12, min(point.x - width / 2, geometry.size.width - width - 12)),
                                y: max(62, point.y + 12)
                            )
                    }
                }
                .allowsHitTesting(false)
            }
            if isShowingAISidebar, let target {
                AIChatView(target: target)
            }
        }
    }

    private func selectSuggestion(_ suggestion: SearchSuggestion) {
        guard let url = suggestion.url else { return }
        searchSuggestions = []
        highlightedSuggestionID = nil
        comfyPortalVM.isSearchFieldFocused = false
        tabManager.addTab(switchTo: true, loadingUrl: url)
    }
}

struct HoverTabInfoView: View {

    let info: HoverTabInfo
    @State private var image: NSImage?

    private var title: String {
        let t = info.tab.webViewModel.pageTitle
        return t.isEmpty ? "Untitled" : t
    }

    private var host: String? {
        info.tab.webViewModel.webView.url?.host()?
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

            if let snap = try? await info.tab.webViewModel.webView.takeSnapshot(configuration: config) {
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
