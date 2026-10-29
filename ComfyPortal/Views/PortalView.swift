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
    @State private var sizing = TabBarSizing()

    @Namespace private var nm

    var body: some View {
        ZStack(alignment: .top) {
            ComfyPortalBackground()

            if let activeTab = tabManager.activeTab {
                WebViewViews(
                    faviconService: faviconService,
                    tabs: tabManager.tabs.map(\.webViewModel),
                    activeTab: activeTab,
                    nm: nm,
                    isShowingAllTabs: isShowingAllTabs,
                    onSelectTab: { tab in
                        withAnimation(.spring) {
                            tabManager.switchTo(tab)
                            isShowingAllTabs = false
                        }
                    }
                )
                .ignoresSafeArea(.all, edges: .bottom)
                .simultaneousGesture(
                    TapGesture().onEnded {
                        sizing.collapseTabView()
                    }
                )
            }

            ComfyPortalTabBar(
                tabManager: tabManager,
                faviconService: faviconService,
                sizing: sizing,
                isShowingAllTabs: $isShowingAllTabs,
                searchSuggestions: $searchSuggestions
            )
        }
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

private struct WebViewViews: View {

    let faviconService: FaviconService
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
            let browserHeight = max(
                1,
                geometry.size.height - 70
            )
            let cardHeight = geometry.size.height * 0.8

            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: -40) {
                        ForEach(tabsToShow, id: \.id) { page in
                            VStack(spacing: isShowingAllTabs ? 8 : 0) {
                                if isShowingAllTabs {
                                    HStack {
                                        if let image = faviconService.favicon(
                                            for: page.currentURL,
                                            declaredAt: page.faviconURL
                                        ) {
                                            Image(uiImage: image)
                                                .resizable()
                                                .scaledToFit()
                                                .frame(width: 20, height: 20)
                                        } else {
                                            Image(systemName: "globe")
                                                .frame(width: 20, height: 20)
                                        }
                                        Text(page.pageTitle)

                                        Spacer()
                                    }
                                    .task {
                                        page.refreshFaviconURL()
                                    }
                                }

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
                                    height: isShowingAllTabs ? cardHeight : browserHeight
                                )
                                .clipShape(.rect(cornerRadius: isShowingAllTabs ? 22 : 0))
                            }
                            .shadow(
                                color: isShowingAllTabs ? .black.opacity(0.2) : .clear,
                                radius: isShowingAllTabs ? 5 : 0
                            )
                            .id(page.id)
                        }
                    }
                    .scrollTargetLayout()
                    .safeAreaPadding(
                        .horizontal,
                        isShowingAllTabs ? geometry.size.width * 0.125 : 0
                    )
                }
                .frame(
                    height: browserHeight,
                    alignment: .top
                )
                .scrollDisabled(!isShowingAllTabs)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .onChange(of: isShowingAllTabs) { _, showing in
                    if showing {
                        scrollProxy.scrollTo(activeTab.id, anchor: .center)
                    }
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
