//
//  TopBar.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import SearchAutoComplete

enum SearchPreference: String, CaseIterable {
    case activeTab = "Regular Tab"
    case splitTab = "Split Tab"
}

/// When Address Bar is focused or there is text in the address bar, show the xmark
/// When we type in text, the searchSuggestions should be populated
/// When we press the xmark this is the cancel all
struct TopBar: View {

    @Environment(DefaultsManager.self) var defaultsManager
    @Bindable var tabManager: TabManager
    @Binding var showSidebar: Bool
    @Binding var showAdvancedVideo: Bool
    @Binding var searchPreference: SearchPreference
    @Binding var searchSuggestions: [SearchSuggestion]
    @Binding var addressBarText: String
    @FocusState.Binding var isAddressBarFocused: Bool
    let onScreenshot: () -> Void
    @State private var isTopBarCollapsed: Bool = false

    private var target: WebViewModel? {
        tabManager.activeTab
    }

    private var height: CGFloat {
        isTopBarCollapsed ? 20 : 50
    }

    /// Updates the rows while the same tab and query are still active.
    private func updateSearchSuggestions(for value: String) {
        guard let target, isAddressBarFocused, !value.isEmpty else {
            clearSearchSuggestions()
            return
        }
        let tabID = target.id
        tabManager.services.searchCoordinator.suggestions(
            for: value,
            with: target.searchEngine,
            tabs: tabManager.rawTabs,
            isPrivate: target.isPrivate
        ) { suggestions in
            guard tabManager.activeTabID == tabID, isAddressBarFocused, addressBarText == value else { return }
            searchSuggestions = suggestions
        }
    }

    private func clearSearchSuggestions() {
        tabManager.services.searchCoordinator.autoCompleteManager.cancel()
        searchSuggestions = []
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
                    if !isAddressBarFocused && addressBarText.isEmpty {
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

                    if isAddressBarFocused || !addressBarText.isEmpty {
                        xmark
                    }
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
            if !newValue {
                clearSearchSuggestions()
            }
        }
        .onChange(of: tabManager.activeTabID) {
            clearSearchSuggestions()
        }
        .onChange(of: addressBarText) { _, newValue in
            updateSearchSuggestions(for: newValue)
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
                Toggle("Show Advanced Video", isOn: $showAdvancedVideo)
                Button("Screenshot") { onScreenshot() }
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

        isAddressBarFocused = false
        addressBarText = ""
        clearSearchSuggestions()
    }

    private var xmark: some View {
        Button {
            withAnimation(.bouncy(duration: 0.4, extraBounce: 0.15)) {
                isAddressBarFocused = false
                clearSearchSuggestions()
                addressBarText = ""
            }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.4))
                .frame(maxWidth: 30, maxHeight: .infinity)
                .background(Color.white.opacity(0.08), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear search")
        .padding(.trailing, 8)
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
