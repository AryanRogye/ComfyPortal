//
//  TopBar.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

struct TopBar: View {

    @Bindable var tabManager: TabManager
    @Binding var showSidebar: Bool
    @State private var addressBarText: String = ""

    var body: some View {
        HStack(spacing: 0) {
            ToolbarButton("sidebar.left") {
                showSidebar = true
            }
            ToolbarButton("chevron.left") {
                tabManager.activeTab?.goBack()
            }
            .disabled(tabManager.activeTab?.canGoBack != true)

            ToolbarButton("chevron.right") {
                tabManager.activeTab?.goForward()
            }
            .disabled(tabManager.activeTab?.canGoForward != true)

            if tabManager.activeTab?.isPrivate == true {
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
                    tabManager.activeTab?.loadURL(addressBarText)
                    addressBarText = ""
                }
                .foregroundStyle(.white)

            Button {
                tabManager.activeTab?.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .padding(.trailing, 8)
        .padding(.vertical, 6)
    }
}
