//
//  TabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

struct TabView: View {

    @Environment(WindowCoordinator.self) private var windowCoordinator

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

    @Namespace private var nm

    private var selectedTabBackgroundColor: Color {
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            return Color(nsColor: nsColor)
        } else {
            return .white
        }
    }

    var iconColor: Color? {
        return tabManager.activeTab?.iconColor ?? nil
    }

    @State private var hoverTask: Task<Void, Never>?
    @State private var latestHoverInfo: HoverTabInfo?
    @State private var isPreviewVisible = false

    var height: CGFloat {
        50
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            HStack {
                addButton
                aiButton

                GeometryReader { geo in
                    TabViewLayout(
                        width: geo.size.width,
                        height: height,
                        activeIndex: tabManager.tabs.firstIndex(where: { $0.id == tabManager.activeTabID }) ?? 0
                    ) {
                        ForEach(tabManager.tabs) { tab in
                            let isActive = tabManager.activeTabID == tab.id

                            TabRow(tab: tab, isActive: isActive, tabManager: tabManager, faviconService: faviconService)
                                .frame(height: 45)
                                .padding(.horizontal, /*isActive ?*/ 6 /*: 4*/)
                                .background {
                                    if isActive {
                                        TabShape()
                                            .fill(selectedTabBackgroundColor)
                                            .matchedGeometryEffect(id: "active-tab", in: nm)
                                            .shadow(
                                                color: .black.opacity(0.2),
                                                radius: 6,
                                                x: -3,
                                                y: 3
                                            )
                                            .shadow(
                                                color: .black.opacity(0.2),
                                                radius: 6,
                                                x: 3,
                                                y: 3
                                            )
                                    }
                                }
                                .contentShape(.rect)
                                .onContinuousHover(coordinateSpace: .named("browser")) { phase in
                                    switch phase {
                                    case .active(let point):
                                        if latestHoverInfo?.tab.id != tab.id {
                                            clearHover()
                                        }
                                        // Freeze the anchor once the delayed preview appears.
                                        guard !isPreviewVisible else { return }
                                        latestHoverInfo = .init(tab: tab, point: point)
                                        if hoverTask == nil {
                                            hoverTask = Task { @MainActor in
                                                try? await Task.sleep(for: .seconds(1))
                                                guard !Task.isCancelled else { return }
                                                isPreviewVisible = true
                                                onHoverAreaForTab(latestHoverInfo)
                                            }
                                        }

                                    case .ended:
                                        // An exit from another row must not clear the current tab.
                                        guard latestHoverInfo?.tab.id == tab.id else { return }
                                        clearHover()
                                    }
                                }
                                .contextMenu {
                                    if let activeTab = tabManager.activeTab {
                                        Button(activeTab.isFrozen ? "Resume" : "Suspend") { tabManager.activeTab?.toggleSuspend() }
                                        Button("Get Now Playing Info") { tabManager.activeTab?.getNowPlayingInfo() }
                                        Button("Debug Visible Text"){ tabManager.activeTab?.debugText() }
                                    }
                                }
                                .onTapGesture {
                                    withAnimation(.snappy(duration: 0.1)) {
                                        tabManager.switchTo(tab: tab)
                                    }
                                }
                                .accessibilityElement(children: .contain)
                                .accessibilityIdentifier("browser.tab")
                        }
                    }
                }
            }
            .padding(.trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .background(Color(hex: "#E0E0E0")!)
        .onDisappear { clearHover() }
    }

    private func clearHover() {
        hoverTask?.cancel()
        hoverTask = nil
        latestHoverInfo = nil
        isPreviewVisible = false
        onHoverAreaForTab(nil)
    }

    // MARK: - Tab Seperator
    @ViewBuilder
    private func tabSeperator(tab: any Tab) -> some View {
        if tab.id != tabManager.tabs.last?.id {
            Rectangle()
                .foregroundStyle(.secondary.opacity(0.5))
                .frame(width: 1, height: 15)
                .padding(.horizontal, 4)
        }
    }

    // MARK: - Tab Button
    private var addButton: some View {
        Button(action: {
            tabManager.addTab(switchTo: true)
            isSearchFieldFocused = true
        }) {
            HoverBackground(outerColor: .clear) {
                Image(systemName: "plus")
                    .frame(width: 35, height: 35)
                    .foregroundStyle(.primary)
                    .fontWeight(.medium)
            }
        }
        .buttonStyle(.plain)
        .padding(.leading, 90)
    }

    // MARK: - AI Button
    @ViewBuilder
    private var aiButton: some View {
        if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook") {
            Button {
                activeTab.showAISidebar = true
            } label: {
                Image("ai")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(.primary)
                    .fontWeight(.medium)
            }
            .buttonStyle(.plain)
            .transition(.opacity)
        }
    }
}

// MARK: - Tab Row
private struct TabRow: View {

    let tab: any Tab
    let isActive: Bool
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    var iconColor: Color {
        if !isActive {
            return .black
        }
        return tabManager.activeTab?.iconColor ?? .black
    }

    var body: some View {
        GeometryReader { geometry in
            Group {
                if geometry.size.width < 80 {
                    if geometry.size.width >= 15 {
                        TabIcon(
                            tab: tab.webViewModel,
                            faviconService: faviconService
                        )
                    } else if geometry.size.width >= 8 {
                        Circle()
                            .fill(.secondary)
                            .frame(width: 4, height: 4)
                    }
                } else {
                    expandedTab(tab)
                }
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height,
                alignment: .center
            )
        }
    }

    private func expandedTab(_ tab: any Tab) -> some View {
        HStack(alignment: .center) {
            TabIcon(tab: tab.webViewModel, faviconService: faviconService)

            Text(tab.webViewModel.pageTitle)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(iconColor)

            Spacer()

            Button(action: { tabManager.closeTab(tab: tab) }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(iconColor.opacity(0.8))
                    .frame(width: 22, height: 22)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(tabManager.tabs.count == 1)
        }
    }
}

// MARK: - Sidebar Tab Icon
private struct TabIcon: View {

    let tab: WebViewModel
    @Bindable var faviconService: FaviconService

    var body: some View {
        if !tab.isPrivate, let favicon = faviconService.favicon(
            for: tab.currentURL,
            declaredAt: tab.faviconURL
        ) {
            Image(nsImage: favicon)
                .resizable()
                .frame(width: 15, height: 15)
                .clipShape(RoundedRectangle(cornerRadius: 2))
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.green.opacity(0.5))
                .frame(width: 15, height: 15)
                .overlay {
                    Image(systemName: tab.isPrivate ? "eye.slash" : "questionmark")
                        .font(.system(size: 14))
                }
        }

    }
}

#Preview {
    // 1. Declare state inside the preview using @Previewable
    @Previewable var mockTabManager = TabManager()
    @Previewable var mockFaviconService = FaviconService()
    @Previewable var mockCoordinator = WindowCoordinator()

    // 2. Inject static, lightweight mock data so the UI renders instantly
    let _ = {
        mockTabManager.addTab(switchTo: false)
        mockTabManager.addTab(switchTo: false)
        mockTabManager.addTab(switchTo: false)
        mockTabManager.addTab(switchTo: false)
        mockTabManager.addTab(switchTo: false)
        mockTabManager.addTab(switchTo: false)
    }()

    TabView(tabManager: mockTabManager, faviconService: mockFaviconService, isSearchFieldFocused: .constant(false)) { info in }
        .environment(mockCoordinator)
        .frame(width: 800)
        .overlay(alignment: .leading) {
            HStack {
                Circle().fill(.red).frame(width: 15, height: 15)
                Circle().fill(.yellow).frame(width: 15, height: 15)
                Circle().fill(.green).frame(width: 15, height: 15)
            }
            .padding(.leading)
        }
}
