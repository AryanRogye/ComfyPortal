//
//  WebViewViews.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/29/26.
//

import SwiftUI
import WebKit

struct WebViewViews: View {
    let faviconService: FaviconService
    let tabs: [WebViewModel]
    let activeTab: WebViewModel
    let isShowingAllTabs: Bool
    let onCloseTab: (WebViewModel) -> Void
    let onSelectTab: (WebViewModel) -> Void

    @State private var selectedPage: WebViewModel.ID?
    @State private var snapshots: [WebViewModel.ID: UIImage] = [:]
    @State private var cardFrames: [WebViewModel.ID: CGRect] = [:]
    @State private var overviewVisible = false
    @State private var hero: BrowserTabTransition?
    @State private var draggingTabID: WebViewModel.ID?

    var body: some View {
        GeometryReader { geometry in
            let browserSize = CGSize(
                width: geometry.size.width,
                height: max(1, geometry.size.height - 70)
            )
            // A preview uses the same proportions as the browser, so its page never crops or stretches.
            let cardSize = CGSize(width: browserSize.width * 0.75, height: browserSize.height * 0.75)

            ZStack(alignment: .topLeading) {

                /// View when all tabs is not showing
                ZStack {
                    /// Preloaded Snapshot of the WKWebViews
                    ForEach(tabs) { page in
                        if page.id != activeTab.id && snapshots[page.id] == nil {
                            BrowserContentView(tab: page, showAdvancedVideo: false)
                                .frame(width: browserSize.width, height: browserSize.height)
                                .background(Color(uiColor: .systemBackground))
                                .clipped()
                                .allowsHitTesting(false)
                                .onChange(of: page.isLoading) { _, loading in
                                    if !loading {
                                        Task { await capture(page) }
                                    }
                                }
                                .zIndex(0)
                                .id(page.id)
                        }
                    }
                    /// Active Browser View
                    BrowserContentView(tab: activeTab, showAdvancedVideo: false)
                        .frame(width: browserSize.width, height: browserSize.height)
                        .background(Color(uiColor: .systemBackground))
                        .clipped()
                        .id(activeTab.id)
                }
                .opacity(overviewVisible || hero != nil ? 0 : 1)
                .transaction { $0.animation = nil }

                ScrollView(.horizontal) {
                    LazyHStack(spacing: -40) {
                        ForEach(tabs) { page in
                            ZStack {
                                BrowserTabCard(
                                    page: page,
                                    image: snapshots[page.id],
                                    faviconService: faviconService,
                                    size: cardSize,
                                    hiddenPreview: hero?.tabID == page.id || foregroundTabs.contains(where: { $0.id == page.id }),
                                    close: { close(page) },
                                    draggingChanged: { dragging in
                                        draggingTabID = dragging ? page.id : nil
                                    }
                                ) {
                                    // Copy the tapped card's frame before activeTab changes.
                                    prepareClosing(page, browserSize: browserSize)
                                    onSelectTab(page)
                                }
                                .id(page.id)
                            }
                        }
                    }
                    .scrollTargetLayout()
                    .frame(height: browserSize.height)
                }
                .contentMargins(.horizontal, (browserSize.width - cardSize.width) / 2, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne, anchor: .center))
                .scrollPosition(id: $selectedPage, anchor: .center)
                .scrollIndicators(.hidden)
                .scrollDisabled(draggingTabID != nil)
                .frame(width: browserSize.width, height: browserSize.height)
                .opacity(overviewVisible ? 1 : 0)
                .allowsHitTesting(overviewVisible)
                .onScrollPhaseChange { _, phase in
                    // A first swipe takes over immediately, including during the opening zoom.
                    if phase == .interacting, hero?.opening == true {
                        withoutAnimation { hero = nil }
                    }
                }
                .onPreferenceChange(BrowserTabFrames.self) { cardFrames = $0 }

                /// This is the transition between opening and closing a tab
                if let hero {
                    BrowserTabHero(
                        transition: hero,
                        onBegin: {
                            overviewVisible = hero.opening
                        },
                        onComplete: {
                            // Ignore completion from an interrupted/replaced transition.
                            guard self.hero?.id == hero.id else { return }
                            self.hero = nil
                        }
                    )
                    .id(hero.id)
                    .transition(.identity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                    // Preserve the carousel's tab order above the opening preview, too.
                    // These replace the same cards below the hero until the handoff completes.
                    ForEach(foregroundTabs) { page in
                        if let frame = cardFrames[page.id] {
                            BrowserTabPreview(image: snapshots[page.id])
                                .frame(width: frame.width, height: frame.height)
                                .clipShape(.rect(cornerRadius: 22))
                                .shadow(color: .black.opacity(0.2), radius: 5)
                                .position(x: frame.midX, y: frame.midY)
                                .opacity(overviewVisible ? 1 : 0)
                                .transition(.identity)
                                .allowsHitTesting(false)
                                .onAppear {
                                    print("Browser Tab Preview Visible")
                                }
                        }
                    }
                }
            }
            .frame(width: browserSize.width, height: browserSize.height, alignment: .topLeading)
            .coordinateSpace(name: "BrowserTabViewport")
            .clipped()
            .onChange(of: activeTab.id, initial: true) { _, tabID in
                if !overviewVisible {
                    withoutAnimation { selectedPage = tabID }
                }
            }
            .task(id: isShowingAllTabs) {
                if isShowingAllTabs {
                    withoutAnimation { selectedPage = activeTab.id }
                    // Show Tab Picker Right away but begin loading all tabs
                    Task {
                        await capture(activeTab)
                        guard !Task.isCancelled else { return }
                        for page in tabs where page.id != activeTab.id && snapshots[page.id] == nil {
                            await capture(page)
                            guard !Task.isCancelled else { return }
                        }
                    }
                    let destination = cardFrames[activeTab.id] ?? CGRect(
                        x: (browserSize.width - cardSize.width) / 2,
                        y: (browserSize.height - cardSize.height - 28) / 2 + 28,
                        width: cardSize.width,
                        height: cardSize.height
                    )
                    withoutAnimation {
                        hero = BrowserTabTransition(
                            tabID: activeTab.id,
                            image: snapshots[activeTab.id],
                            from: CGRect(origin: .zero, size: browserSize),
                            to: destination,
                            opening: true
                        )
                    }
                } else if overviewVisible {
                    if hero?.opening != false {
                        prepareClosing(activeTab, browserSize: browserSize)
                    }
                }
            }
        }
    }

    private var foregroundTabs: [WebViewModel] {
        guard let hero, hero.opening,
              let index = tabs.firstIndex(where: { $0.id == hero.tabID }) else { return [] }
        return Array(tabs.dropFirst(index + 1))
    }

    private func close(_ page: WebViewModel) {
        guard let index = tabs.firstIndex(where: { $0.id == page.id }) else { return }
        withAnimation(.snappy) {
            if selectedPage == page.id {
                selectedPage = index + 1 < tabs.count ? tabs[index + 1].id : tabs.prefix(index).last?.id
            }
            snapshots[page.id] = nil
            cardFrames[page.id] = nil
            onCloseTab(page)
        }
    }

    private func prepareClosing(_ page: WebViewModel, browserSize: CGSize) {
        let frame = cardFrames[page.id] ?? CGRect(origin: .zero, size: browserSize)
        withoutAnimation {
            hero = BrowserTabTransition(
                tabID: page.id,
                image: snapshots[page.id],
                from: frame,
                to: CGRect(origin: .zero, size: browserSize),
                opening: false
            )
        }
    }

    @MainActor
    private func capture(_ page: WebViewModel) async {
        guard page.webView.bounds.width > 0, page.webView.bounds.height > 0 else { return }
        let configuration = WKSnapshotConfiguration()
        configuration.snapshotWidth = NSNumber(value: Double(min(page.webView.bounds.width, 600)))
        if let image = try? await page.webView.takeSnapshot(configuration: configuration) {
            guard !Task.isCancelled else { return }
            snapshots[page.id] = image
        }
    }

    private func withoutAnimation(_ action: () -> Void) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction, action)
    }
}

private struct BrowserTabCard: View {
    let page: WebViewModel
    let image: UIImage?
    let faviconService: FaviconService
    let size: CGSize
    let hiddenPreview: Bool
    let close: () -> Void
    let draggingChanged: (Bool) -> Void
    let select: () -> Void

    @State private var verticalDrag: Bool?
    @State private var dragOffset: CGFloat = 0
    @State private var dismissing = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                if let icon = faviconService.favicon(for: page.currentURL, declaredAt: page.faviconURL) {
                    Image(uiImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                } else {
                    Image(systemName: "globe")
                        .frame(width: 20, height: 20)
                }
                Text(page.pageTitle)
                    .lineLimit(1)
                // 40 width because the LazyHStack uses -40
                Rectangle()
                    .fill(.clear)
                    .frame(width: 40)
                Spacer()
            }
            .frame(height: 20)

            BrowserTabPreview(image: image)
                .frame(width: size.width, height: size.height)
                .clipShape(.rect(cornerRadius: 22))
                .overlay {
                    RoundedRectangle(cornerRadius: 22)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.2), radius: 5)
                .opacity(hiddenPreview ? 0 : 1)
                .background {
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: BrowserTabFrames.self,
                            value: [page.id: geometry.frame(in: .named("BrowserTabViewport"))]
                        )
                    }
                }
        }
        .frame(width: size.width)
        .contentShape(Rectangle())
        .offset(y: dragOffset)
        .opacity(dismissing ? 0 : 1)
        .onTapGesture {
            if !dismissing { select() }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    if verticalDrag == nil {
                        verticalDrag = abs(value.translation.height) > abs(value.translation.width)
                        if verticalDrag == true {
                            draggingChanged(true)
                        }
                    }
                    guard verticalDrag == true, !dismissing else { return }
                    dragOffset = min(0, value.translation.height)
                }
                .onEnded { value in
                    let wasVertical = verticalDrag == true
                    verticalDrag = nil
                    draggingChanged(false)
                    guard wasVertical, !dismissing else { return }
                    let shouldClose = value.translation.height < -max(100, size.height * 0.2)
                        || (value.translation.height < -30 && value.predictedEndTranslation.height < -size.height * 0.4)
                    if shouldClose {
                        withAnimation(.easeOut(duration: 0.2), completionCriteria: .removed) {
                            dragOffset = -size.height - 200
                            dismissing = true
                        } completion: {
                            close()
                        }
                    } else {
                        withAnimation(.snappy) { dragOffset = 0 }
                    }
                }
        )
        .onDisappear {
            if verticalDrag == true { draggingChanged(false) }
        }
    }
}

private struct BrowserTabPreview: View {
    let image: UIImage?

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color(uiColor: .systemBackground)
                if let image {
                    // Preserve the page's aspect ratio; never reflow the live DOM during the zoom.
                    Image(uiImage: image)
                        .resizable()
                        .frame(
                            width: geometry.size.width,
                            height: geometry.size.width * image.size.height / max(image.size.width, 1)
                        )
                        .frame(width: geometry.size.width, height: geometry.size.height, alignment: .top)
                        .clipped()
                } else {
                    Image(systemName: "globe")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

private struct BrowserTabTransition: Identifiable {
    let id = UUID()
    let tabID: WebViewModel.ID
    let image: UIImage?
    let from: CGRect
    let to: CGRect
    let opening: Bool
}

private struct BrowserTabHero: View {
    let transition: BrowserTabTransition
    let onBegin: () -> Void
    let onComplete: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        let from = transition.from
        let to = transition.to
        BrowserTabPreview(image: transition.image)
            .frame(
                width: from.width + (to.width - from.width) * progress,
                height: from.height + (to.height - from.height) * progress
            )
            .clipShape(.rect(cornerRadius: transition.opening ? 22 * progress : 22 * (1 - progress)))
            .position(
                x: from.midX + (to.midX - from.midX) * progress,
                y: from.midY + (to.midY - from.midY) * progress
            )
            .onAppear {
                withAnimation(
                    .smooth(duration: 0.38),
                    completionCriteria: .removed
                ) {
                    progress = 1
                    onBegin()
                } completion: {
                    onComplete()
                }
            }
    }
}

private struct BrowserTabFrames: PreferenceKey {
    static var defaultValue: [WebViewModel.ID: CGRect] = [:]

    static func reduce(value: inout [WebViewModel.ID: CGRect], nextValue: () -> [WebViewModel.ID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
