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
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService

    @FocusState private var isQueryFieldFocused: Bool

    private var newTabBackground: Color {
        tab.isPrivate
        ? Constants.Theme(colorScheme).newTabPrivateBackground
        : Constants.Theme(colorScheme).newTabBackground
    }

    private var iconOffset: CGFloat {
        40
    }

    var body: some View {
        newTabBackground
        VStack(spacing: 12) {
            NewTabHeaderView(
                tab: tab,
                isQueryFieldFocused: $isQueryFieldFocused
            )
            .offset(y: iconOffset)

            NewTabQueryField(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                tab: tab,
                faviconService: faviconService,
                isQueryFieldFocused: $isQueryFieldFocused,
                background: newTabBackground
            )

            /// For Now Will Stay Commented
//            NewTabConnectorUpdatesSection()
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 32)
        .padding(.vertical, 16)
        // Keep the search field anchored while the suggestions grow below it.
        .padding(.top, 157)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .top
        )
        /// clicking empty space puts focus back in the field
        .contentShape(Rectangle())
        .onTapGesture {
            isQueryFieldFocused = false
        }
        .task {
            // Let the previous tab's field editor detach before requesting focus.
            await Task.yield()
            guard !Task.isCancelled else { return }
            isQueryFieldFocused = true
        }
    }
}
