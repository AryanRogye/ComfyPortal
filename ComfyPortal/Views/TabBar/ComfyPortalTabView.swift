//
//  ComfyPortalTabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI
import Defaults

struct ComfyPortalTabView: View {

    @Environment(DefaultsManager.self) private var defaultsManager
    @Bindable var tabManager: TabManager
    let target: WebViewModel?
    @Bindable var sizing: TabBarSizing
    @Binding var isShowingAllTabs: Bool
    @FocusState.Binding var isSearchFocused: Bool
    @Binding var search: String
    @Binding var searchSuggestions: [SearchSuggestion]

    @Default(.searchEngine)
    private var searchEngine: SearchEngine

    /// While Searching we can call this to get a list
    /// of searchSuggestions (uses users history)
    public func searching(
        _ value: String
    ) -> [SearchSuggestion] {
        return tabManager.services.searchCoordinator.suggestions(
            for: value,
            with: searchEngine,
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
                withAnimation(.spring) {
                    isShowingAllTabs = false
                }
                sizing.expandTabView()
            }
            .frame(maxWidth: .infinity, alignment: .center)

            if !sizing.showExpandedTabView {
                HStack {
                    if !isShowingAllTabs && !tabManager.tabs.isEmpty {
                        Button {
                            withAnimation(.spring) {
                                self.tabManager.activeRawTab?.webViewModel.loadScreenshot()
                                isShowingAllTabs = true
                            }
                        } label: {
                            tabsButton
                        }
                        .buttonStyle(PortalTabBarButton())
                        .transition(.move(edge: .leading))
                    }

                    Spacer()

                    NavigationLink {
                        SettingsView(tabManager: tabManager)
                            .environment(defaultsManager)
                    } label: {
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
        tabManager.addTab(url: search)

        isSearchFocused = false
        search = ""
        searchSuggestions = []
        sizing.collapseTabView()
        isShowingAllTabs = false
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
