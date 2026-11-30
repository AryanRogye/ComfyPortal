//
//  NewTabPageView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI
import Defaults

/// ComfyPortal's native landing page, shown over a tab while
/// `WebViewModel.isShowingNewTabPage` is true.
///
/// Submitting the field calls `tab.loadURL(_:)`, which clears
/// `isShowingNewTabPage` and the page goes away.
///
/// Example:
///     Press `+`, type `github.com`, press Return -> the tab loads GitHub.
struct NewTabPageView: View {

    @Environment(\.colorScheme) private var colorScheme
    @Bindable var tabManager: TabManager
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService

    @FocusState private var isQueryFieldFocused: Bool

    private var newTabBackground: Color {
        Constants.Theme(colorScheme).newTabBackground
    }

    var body: some View {
        newTabBackground
        VStack(spacing: 28) {
            NewTabHeaderView(tab: tab)
                .padding(.top, 150)

            NewTabQueryField(
                tabManager: tabManager,
                tab: tab,
                faviconService: faviconService,
                isQueryFieldFocused: $isQueryFieldFocused,
                background: newTabBackground
            )

            /// For Now Will Stay Commented
//            NewTabConnectorUpdatesSection()

            Spacer()
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 32)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .center
        )
        .background(newTabBackground)
        /// clicking empty space puts focus back in the field
        .contentShape(Rectangle())
        .onTapGesture {
            isQueryFieldFocused = false
        }
        .onAppear {
            isQueryFieldFocused = true
        }
    }
}
