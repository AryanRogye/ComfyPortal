//
//  TabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

struct NSTabRow: View {

    let tab: any Tab
    let isActive: Bool
    let isDisabled: Bool
    let color: Color?
    @Bindable var faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    var backgroundColor: Color? = nil
    var useColorOnTabIcon: Bool = false
    var horizontalPadding: CGFloat = 0

    var iconColor: Color {
        if !isActive {
            return .primary
        }
        return color ?? .primary
    }

    var body: some View {
        GeometryReader { geometry in
            Group {
                if geometry.size.width < 80 {
                    if geometry.size.width >= 15 {
                        TabIcon(
                            tab: tab.webViewModel,
                            faviconService: faviconService,
                            backgroundColor: backgroundColor,
                            useColorOnTabIcon: useColorOnTabIcon
                        )
                    } else {
                        Circle()
                            .fill(.secondary)
                            .frame(width: 4, height: 4)
                    }
                } else {
                    expandedTab(tab)
                        .padding(.horizontal, horizontalPadding)
                }
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height,
                alignment: .center
            )
        }
        .padding(.horizontal, 6)
    }

    private func expandedTab(_ tab: any Tab) -> some View {
        HStack(alignment: .center) {
            TabIcon(
                tab: tab.webViewModel,
                faviconService: faviconService,
                backgroundColor: backgroundColor,
                useColorOnTabIcon: useColorOnTabIcon
            )

            Text(tab.webViewModel.pageTitle)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(iconColor)

            Spacer()

            Button(action: {
                onCloseTab(tab)
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(iconColor.opacity(0.8))
                    .frame(width: 22, height: 22)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .accessibilityIdentifier("closeTabButton")
        }
    }
}

// MARK: - Sidebar Tab Icon
private struct TabIcon: View {

    let tab: WebViewModel
    @Bindable var faviconService: FaviconService
    var backgroundColor: Color? = nil
    var useColorOnTabIcon: Bool = false

    var body: some View {
        if !tab.isPrivate, let favicon = faviconService.favicon(
            for: tab.currentURL,
            declaredAt: tab.faviconURL,
            backgroundColor: backgroundColor,
            useColorOnTabIcon: useColorOnTabIcon,
            lightFaviconURL: tab.lightFaviconURL,
            darkFaviconURL: tab.darkFaviconURL
        ) {
            Image(nsImage: favicon)
                .resizable()
                .frame(width: 15, height: 15)
                .clipShape(RoundedRectangle(cornerRadius: 2))
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.green.opacity(0.5))
                .frame(width: 15, height: 15)
                .overlay {
                    Image(systemName: tab.isPrivate ? "eye.slash" : "questionmark")
                        .font(.system(size: 8))
                }
        }

    }
}
