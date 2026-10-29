//
//  PortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import PhotosUI
import WebKit

/// Main screen: full-bleed web view + tab bar + navigation toolbar.
struct PortalView: View {

    @State private var passkeyService = PasskeyService()
    @State private var faviconService = FaviconService()
    @State private var tabManager = TabManager()
    @State private var defaultsManager = DefaultsManager()

    @State private var showAdvancedVideo = false
    @Environment(\.scenePhase) private var scenePhase

    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var isShowingAllTabs: Bool = false

    @Namespace private var nm

    var body: some View {
        ZStack {
            ComfyPortalBackground()

            if let activeTab = tabManager.activeTab {
//                GeometryReader { geo in
//                    if isShowingAllTabs {
                        AllWebViewViews(
                            tabs: tabManager.tabs.map(\.webViewModel),
                            activeTab: activeTab,
                            nm: nm,
                            isShowingAllTabs: isShowingAllTabs,
                            onSelectTab: { tab in
                                // The preview and browser share one WKWebView.
                                // Remove the preview without an overlapping transition.
                                var transaction = Transaction(animation: nil)
                                transaction.disablesAnimations = true
                                withTransaction(transaction) {
                                    tabManager.switchTo(tab)
                                    isShowingAllTabs = false
                                }
                            }
                        )
//                        .frame(
//                            width: geo.size.width,
//                            height: max(1,(geo.size.height + geo.safeAreaInsets.bottom) - 70)
//                        )
//                    } else {
//                        BrowserContentView(
//                            tab: activeTab,
//                            showAdvancedVideo: showAdvancedVideo
//                        )
//                        .frame(
//                            width: geo.size.width,
//                            height: max(1,(geo.size.height + geo.safeAreaInsets.bottom) - 70)
//                        )
//                    }
//                }
            }

            ComfyPortalTabBar(
                tabManager: tabManager,
                faviconService: faviconService,
                isShowingAllTabs: $isShowingAllTabs,
                searchSuggestions: $searchSuggestions
            )
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    passkeyService.refreshAuthorizationState()
                case .background:
                    tabManager.saveTabs()
                    Task { await MicrosoftSessionStore.shared.saveSnapshot() }
                default:
                    break
                }
            }
        }
    }
}

private struct AllWebViewViews: View {

    let tabs: [WebViewModel]
    let activeTab: WebViewModel
    let nm: Namespace.ID
    let isShowingAllTabs: Bool
    let onSelectTab: (WebViewModel) -> Void

    var tabsToShow: [WebViewModel] {
        isShowingAllTabs ? tabs : [activeTab]
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: -40) {
                        ForEach(tabsToShow, id: \.id) { page in
                            ZStack {
                                BrowserContentView(
                                    tab: page,
                                    showAdvancedVideo: false
                                )
                                .allowsHitTesting(!isShowingAllTabs)

                                if isShowingAllTabs {
                                    Color.clear
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            onSelectTab(page)
                                        }
                                }
                            }
                            .frame(
                                width: geometry.size.width * (isShowingAllTabs ? 0.75 : 1),
                                height: geometry.size.height * (isShowingAllTabs ? 0.7 : 1)
                            )
                            .visualEffect { content, proxy in
                                let frame = proxy.frame(in: .scrollView)
                                let distance = abs(frame.midX - geometry.size.width / 2)
                                let progress = min(distance / geometry.size.width, 1)

                                let scale = isShowingAllTabs
                                ? 1 - progress * 0.1
                                : 1.0

                                return content.scaleEffect(scale)
                            }
                            .id(page.id)
                        }
                    }
                    .scrollTargetLayout()
                    .safeAreaPadding(
                        .horizontal,
                        isShowingAllTabs ? geometry.size.width * 0.125 : 0
                    )
                }
                .scrollDisabled(!isShowingAllTabs)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .onChange(of: activeTab.id, initial: true) { _, tabID in
                        scrollProxy.scrollTo(tabID, anchor: .center)
                }
            }
        }
    }
}


// working code
//private struct AllWebViewViews: View {
//
//    let tabs: [WebViewModel]
//    let activeTab: WebViewModel
//    let nm: Namespace.ID
//    let onSelectTab: (WebViewModel) -> Void
//
//    init(
//        tabs: [WebViewModel],
//        activeTab: WebViewModel,
//        nm: Namespace.ID,
//        onSelectTab: @escaping (WebViewModel) -> Void
//    ) {
//        self.tabs = tabs
//        self.activeTab = activeTab
//        self.nm = nm
//        self.onSelectTab = onSelectTab
//    }
//
//
//    var body: some View {
//        GeometryReader { geometry in
//            ScrollViewReader { scrollProxy in
//                ScrollView(.horizontal) {
//                    LazyHStack(spacing: -40) {
//                        ForEach(tabs, id: \.id) { page in
//                            ZStack {
//                                BrowserContentView(
//                                    tab: page,
//                                    showAdvancedVideo: false
//                                )
//                                .allowsHitTesting(false)
//
//                                Color.clear
//                                    .contentShape(Rectangle())
//                                    .onTapGesture {
//                                        onSelectTab(page)
//                                    }
//                            }
//                            .frame(
//                                width: geometry.size.width * 0.75,
//                                height: geometry.size.height * 0.7
//                            )
//                            .visualEffect { content, proxy in
//                                let frame = proxy.frame(in: .scrollView)
//                                let distance = abs(frame.midX - geometry.size.width / 2)
//                                let progress = min(distance / geometry.size.width, 1)
//
//                                return content.scaleEffect(1 - progress * 0.1)
//                            }
//                            .id(page.id)
//                        }
//                    }
//                    .scrollTargetLayout()
//                    .safeAreaPadding(
//                        .horizontal,
//                        geometry.size.width * 0.125
//                    )
//                }
//                .scrollTargetBehavior(.viewAligned)
//                .scrollIndicators(.hidden)
//                .onChange(of: activeTab.id, initial: true) { _, tabID in
//                    scrollProxy.scrollTo(tabID, anchor: .center)
//                }
//            }
//        }
//    }
//}
