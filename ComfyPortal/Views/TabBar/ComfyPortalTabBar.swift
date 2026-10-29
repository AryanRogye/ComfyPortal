//
//  ComfyPortalTabBar.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI

@Observable
@MainActor
private final class TabBarSizing {
    var height: CGFloat = 70
    var startingHeight: CGFloat = 70
    let minHeight: CGFloat = 70
    var maxHeight: CGFloat? = nil
    let minRadius: CGFloat = 0
    let maxRadius: CGFloat = 32

    var showExpandedTabView: Bool = false

    var heightPhase: CGFloat {
        guard let maxHeight, maxHeight > minHeight else { return 0 }

        return min(max((height - minHeight) / (maxHeight - minHeight), 0), 1)
    }

    var cornerRadius: CGFloat {
        return minRadius + heightPhase * (maxRadius - minRadius);
    }

    var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius)
    }

    func expandTabView() {
        guard let maxHeight else { return }
        withAnimation(.snappy) {
            self.height = maxHeight
        }
        self.startingHeight = height
        triggerTabView()
    }

    func collapseTabView() {
        withAnimation(.snappy) {
            self.height = minHeight
        }
        self.startingHeight = height
        triggerTabView()
    }


    func triggerTabView() {
        let shouldShow = heightPhase >= 0.85

        guard showExpandedTabView != shouldShow else { return }

        withAnimation(.easeInOut(duration: 0.2)) {
            showExpandedTabView = shouldShow
        }
    }
}

struct ComfyPortalTabBar: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var searchSuggestions: [SearchSuggestion]
    @State private var sizing = TabBarSizing()

    private var target: WebViewModel? {
        tabManager.activeTab
    }

    @FocusState private var isSearchFocused
    @State private var search: String = ""

    var body: some View {
        GeometryReader { geo in
            VStack {
                TabView(
                    tabManager: tabManager,
                    target: target,
                    sizing: sizing,
                    isSearchFocused: $isSearchFocused,
                    search: $search,
                    searchSuggestions: $searchSuggestions,
                )
                if sizing.showExpandedTabView {
                    SearchSuggestionsList(
                        searchSuggestions: searchSuggestions,
                        faviconService: faviconService,
                        onSearch: searchSuggestion
                    )
                }

                Spacer()
            }
            .padding(.horizontal, sizing.showExpandedTabView ? 16 : 26)
            .padding(.vertical)
            .frame(width: geo.size.width, height: sizing.height)
            .clipShape(sizing.shape)
            .glassEffect(.regular, in: sizing.shape)
            .background {
                sizing.shape
                    .stroke(
                        .ultraThinMaterial,
                        lineWidth: 1
                    )
            }
            .contentShape(sizing.shape)
            .gesture(
                DragGesture(coordinateSpace: .named("TabBarDragSpace"))
                    .onChanged { value in
                        guard let maxHeight = sizing.maxHeight else { return }
                        sizing.height = min(
                            max(sizing.minHeight, sizing.startingHeight - value.translation.height),
                            maxHeight
                        )

                        sizing.triggerTabView()
                    }
                    .onEnded { value in
                        guard let maxHeight = sizing.maxHeight else { return }
                        let target: CGFloat

                        if value.translation.height > 0 {
                            // Dragged down → always collapse
                            target = sizing.minHeight
                        } else {
                            // Dragged up → expand if past halfway
                            target = sizing.heightPhase >= 0.25
                            ? maxHeight
                            : sizing.minHeight
                        }
                        withAnimation(.snappy) {
                            sizing.height = target
                        }

                        sizing.startingHeight = target
                        sizing.triggerTabView()
                    }
            )
            .position(
                x: geo.size.width / 2,
                y: (geo.size.height + geo.safeAreaInsets.bottom) - sizing.height / 2
            )
        }
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: { newValue in
            if !sizing.showExpandedTabView {
                self.sizing.maxHeight = newValue.height * 0.75
            }
        }
        .coordinateSpace(name: "TabBarDragSpace")
    }

    private func searchSuggestion(_ suggestion: SearchSuggestion) {
        if let target {
            if let url = suggestion.url {
                // This search flow was ported from macOS, where open-tab suggestions
                // switch to the existing tab. On iOS, selecting a suggestion should
                // continue navigation in the current/new tab, so we intentionally
                // load the URL instead of calling tabManager.switchTo(_:).
                target.loadURL(url.absoluteString)
                searchSuggestions.removeAll()
                withAnimation(.bouncy(duration: 0.4, extraBounce: 0.15)) {
                    isSearchFocused = false
                    sizing.collapseTabView()
                    search = ""
                }
            }
        }
    }
}

private struct TabView: View {

    @Bindable var tabManager: TabManager
    let target: WebViewModel?
    @Bindable var sizing: TabBarSizing
    @FocusState.Binding var isSearchFocused: Bool
    @Binding var search: String
    @Binding var searchSuggestions: [SearchSuggestion]

    /// While Searching we can call this to get a list
    /// of searchSuggestions (uses users history)
    public func searching(
        _ value: String
    ) -> [SearchSuggestion] {
        guard let target else { return [] }
        return tabManager.services.searchCoordinator.suggestions(
            for: value,
            with: target.searchEngine,
            tabs: tabManager.rawTabs
        )
    }

    var body: some View {
        ZStack {
            HStack {
                if sizing.showExpandedTabView {
                    TextField("Search...", text: $search)
                        .focused($isSearchFocused)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .padding(.leading, 8)
                        .onSubmit {
                            searchText()
                        }
                        .onChange(of: search) { _, newValue in
                            guard !newValue.isEmpty else {
                                searchSuggestions = []
                                return
                            }
                            self.searchSuggestions = self.searching(newValue)
                        }

                } else {
                    Image(systemName: "plus")
                        .padding(12)
                        .contentShape(.rect)
                }
            }
            .contentShape(.rect)
            .frame(
                maxWidth: sizing.showExpandedTabView
                ? .infinity
                : 100
            )
            .background {
                RoundedRectangle(cornerRadius: sizing.maxRadius)
                    .fill(.white.opacity(0.1))
            }
            .onTapGesture {
                sizing.expandTabView()
            }
            .frame(maxWidth: .infinity, alignment: .center)

            if !sizing.showExpandedTabView {
                HStack {
                    Button {} label: {
                        tabsButton
                    }
                    .buttonStyle(PortalTabBarButton())
                    .transition(.move(edge: .leading))

                    Spacer()

                    Button {} label: {
                        Image(systemName: "gear")
                            .padding(4)
                            .glassEffect(.regular, in: .circle)
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .trailing))
                }
                .opacity(1 - (sizing.heightPhase * 2))
            }
        }
        .animation(.snappy(duration: 0.3), value: sizing.showExpandedTabView)
        /// When TextField is shown focus it
        .onChange(of: sizing.showExpandedTabView) { _, newValue in
            isSearchFocused = newValue
        }
    }

    private func searchText() {
        target?.loadURL(search)

        isSearchFocused = false
        search = ""
        searchSuggestions = []
        sizing.collapseTabView()
    }

    private var tabShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
    }

    private var tabsButton: some View {
        ZStack {
            tabShape
                .fill(.regularMaterial)
                .frame(width: sizing.minHeight - 45, height: sizing.minHeight - 40)
                .overlay {
                    tabShape
                        .stroke(
                            Color.primary.opacity(0.1)
                        )
                }
                .compositingGroup()
                .rotationEffect(.degrees(-15))
                .offset(x: -3, y: 3)

            tabShape
                .fill(.regularMaterial)
                .frame(width: sizing.minHeight - 45, height: sizing.minHeight - 40)
                .overlay {
                    tabShape
                        .stroke(
                            Color.primary.opacity(0.1)
                        )
                }
                .compositingGroup()
                .rotationEffect(.degrees(5))
                .offset(x: 10, y: -7)
        }
    }
}

#Preview {
    ComfyPortalTabBar(
        tabManager: TabManager(),
        faviconService: FaviconService(),
        searchSuggestions: .constant([]),
    )
}
