//
//  TopBar.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

enum SearchPreference: String, CaseIterable {
    case activeTab = "Regular Tab"
    case splitTab = "Split Tab"
}

struct TopBar: View {

    @Environment(DefaultsManager.self) var defaultsManager
    @Bindable var tabManager: TabManager
    @Binding var showSidebar: Bool
    @Binding var showAdvancedVideo: Bool
    let onScreenshot: (SearchPreference) -> Void
    @State private var addressBarText: String = ""
    @State private var isTopBarCollapsed: Bool = false
    @State private var searchPreference: SearchPreference = .activeTab

    @FocusState private var isAddressBarFocused: Bool

    private var searchPreferenceTarget: SearchPreference {
        /// if tabManager splitTab is not set then we return activeTab no matter what
        /// or we send back the searchPreference
        (tabManager.splitTab == nil ? .activeTab : searchPreference)
    }
    private var target: WebViewModel? {
        (searchPreference == .splitTab ? tabManager.splitTab : nil) ?? tabManager.activeTab
    }

    private var height: CGFloat {
        isTopBarCollapsed ? 20 : 50
    }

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
        HStack(spacing: 0) {
            if isTopBarCollapsed {
                Rectangle()
                    .fill(.clear)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        isTopBarCollapsed = false
                    }
            } else {
                HStack(alignment: .center, spacing: 0) {
                    if !isAddressBarFocused {
                        ToolbarButton("sidebar.left") {
                            showSidebar = true
                        }
                        .debugBorder(defaultsManager: defaultsManager)

                        ToolbarButton("chevron.left") {
                            target?.goBack()
                        }
                        .disabled(target?.canGoBack != true)
                        .debugBorder(defaultsManager: defaultsManager)

                        ToolbarButton("chevron.right") {
                            target?.goForward()
                        }
                        .disabled(target?.canGoForward != true)
                        .debugBorder(defaultsManager: defaultsManager)

                        if target?.isPrivate == true {
                            Label("Private", systemImage: "eye.slash.fill")
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .padding(.horizontal, 8)
                                .debugBorder(defaultsManager: defaultsManager)
                        }
                    }

                    addressBar
                        .debugBorder(defaultsManager: defaultsManager)
                }
                .transition(.move(edge: .top))
            }
        }
        .animation(
            .bouncy(duration: 0.4, extraBounce: 0.15),
            value: isTopBarCollapsed
        )
        .animation(
            .bouncy(duration: 0.4, extraBounce: 0.15),
            value: isAddressBarFocused
        )
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .background(.ultraThinMaterial)
        .debugBorder(defaultsManager: defaultsManager)
        .simultaneousGesture(DragGesture()
            .onChanged { value in
                guard !isAddressBarFocused else { return }
                print("Translation: \(value.translation.height)")
                if value.translation.height < -40 && !isTopBarCollapsed {
                    isTopBarCollapsed = true
                } else if value.translation.height > 20 && isTopBarCollapsed {
                    isTopBarCollapsed = false
                }
            }
        )
        .onChange(of: isAddressBarFocused) { _, newValue in
            /// if focused and we're collapsed show the top bar
            /// this only happens on a weird state
            if newValue && isTopBarCollapsed {
                isTopBarCollapsed = false
            }
        }
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.4))
                .frame(height: 20)
                .debugBorder(defaultsManager: defaultsManager)

            TextField("Search or enter URL", text: $addressBarText)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .focused($isAddressBarFocused)
                .submitLabel(.go)
                .onSubmit {
                    search()
                }
                .foregroundStyle(.white)
                .frame(height: 20)
                .debugBorder(defaultsManager: defaultsManager)

            Button {
                target?.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(height: 20)
                    .contentShape(Rectangle())
            }
            .debugBorder(defaultsManager: defaultsManager)

            Menu {
                if tabManager.splitTab != nil {
                    Picker("Search Preference", selection: $searchPreference) {
                        ForEach(SearchPreference.allCases, id: \.self) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Toggle("Show Advanced Video", isOn: $showAdvancedVideo)
                Button("Screenshot") { onScreenshot(searchPreferenceTarget) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(height: 20)
                    .contentShape(Rectangle())
                    .debugBorder(defaultsManager: defaultsManager)
            }
            .padding(.leading, 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 8)
    }

    private func search() {
        target?.loadURL(addressBarText)
        addressBarText = ""
    }
}

fileprivate extension View {
    func debugBorder(defaultsManager: DefaultsManager) -> some View {
        self
            .modifier(BorderViewModifier(defaultsManager: defaultsManager))
    }
}
private struct BorderViewModifier: ViewModifier {

    @Bindable var defaultsManager: DefaultsManager

    func body(content: Content) -> some View {
        #if DEBUG
        content
            .border(Color.white, width: defaultsManager.showTopBarBorder ? 1 : 0)
        #else
        content
        #endif
    }
}
