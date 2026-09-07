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

    @Bindable var tabManager: TabManager
    @Binding var showSidebar: Bool
    @State private var addressBarText: String = ""
    @State private var searchPreference: SearchPreference = .activeTab

    var target: WebViewModel? {
        (searchPreference == .splitTab ? tabManager.splitTab : nil) ?? tabManager.activeTab
    }

    var body: some View {
        HStack(spacing: 0) {
            ToolbarButton("sidebar.left") {
                showSidebar = true
            }
            ToolbarButton("chevron.left") {
                target?.goBack()
            }
            .disabled(target?.canGoBack != true)

            ToolbarButton("chevron.right") {
                target?.goForward()
            }
            .disabled(target?.canGoForward != true)

            if target?.isPrivate == true {
                Label("Private", systemImage: "eye.slash.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 8)
            }

            addressBar
        }
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .frame(height: 50)
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.4))

            TextField("Search or enter URL", text: $addressBarText)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.webSearch)
                .submitLabel(.go)
                .onSubmit {
                    search()
                }
                .foregroundStyle(.white)

            Button {
                target?.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
            }

            if tabManager.splitTab != nil {
                Menu {
                    Picker("Search Preference", selection: $searchPreference) {
                        ForEach(SearchPreference.allCases, id: \.self) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                } label: {
                    Image(systemName: "rectangle.split.2x1")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.4))
                }
                .padding(.leading, 4)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .padding(.trailing, 8)
        .padding(.vertical, 6)
    }

    private func search() {
        target?.loadURL(addressBarText)
        addressBarText = ""
    }
}
