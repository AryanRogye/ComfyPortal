//
//  SearchView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

struct SearchView: View {

    @Bindable var tabManager: TabManager
    @State var search: String = ""

    @State private var isSearchFieldFocused: Bool = false
    @State private var hoveringOverSearch: Bool = false

    @Default(.searchEngine)
    private var searchEngine

    private var target: WebViewModel? {
        tabManager.activeTab
    }

    var body: some View {
        HStack {
            SearchViewButton("chevron.left") {
                target?.goBack()
            }
            .disabled(target?.canGoBack != true)

            SearchViewButton("chevron.right") {
                target?.goForward()
            }
            .disabled(target?.canGoForward != true)

            textfield
        }
        .padding(.leading, 8)
        .padding(.trailing)
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background {
            VisualEffectView()
        }
    }

    var textFieldBackground: Color {
        if isSearchFieldFocused {
            return .white
        }
        return hoveringOverSearch ? .gray.opacity(0.2) : .gray.opacity(0.1)
    }

    private func search(_ search: String) {
        target?.loadURL(search)
    }

    // MARK: - Textfield
    private var textfield: some View {
        HStack(alignment: .center) {
            Button(action: {
                isSearchFieldFocused = false
                if let url = target?.currentURL?.absoluteString {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(url, forType: .string)
                }
            }) {
                HoverBackground(innerColor: .primary.opacity(0.1)) {
                    Image(systemName: "link")
                        .foregroundStyle(.black)
                        .padding(3)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 18)

            ComfyTextField(
                placeholder: "Search with \(searchEngine.rawValue) or enter address",
                text: $search,
                isFocused: $isSearchFieldFocused,
                selectAllOnFocus: true,
                onSubmit: {
                    if search.isEmpty { return }
                    search(search)
                    isSearchFieldFocused = false
                },
                onFocusRequest: {},
                onFocusChange: { _ in },
                onTextChange: { _ in }
            )
        }
        .padding(.leading, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                isSearchFieldFocused = true
            }
        )
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(textFieldBackground)
                .padding(.vertical, 3)
                .onTapGesture {
                    isSearchFieldFocused = true
                }
        }
        .onHover { hovering in
            if isSearchFieldFocused {
                hoveringOverSearch = false
            } else {
                hoveringOverSearch = hovering
            }
        }
        .onChange(of: isSearchFieldFocused) { _, newValue in
            if newValue {
                hoveringOverSearch = false
            }
        }
        .animation(.bouncy, value: hoveringOverSearch)
    }
}

private struct SearchViewButton: View {
    let systemName: String
    let action: () -> Void

    init(_ systemName: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HoverBackground(innerColor: .primary.opacity(0.1)) {
                Image(systemName: systemName)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.8))
                    .frame(width: 34, height: 36)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SearchView(tabManager: TabManager())
}
