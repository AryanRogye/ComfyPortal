//
//  SidebarTabButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

struct SidebarTabButton: View {

    @Bindable var tab: WebViewModel
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let isReorderingEnabled: Bool
    let isWiggling: Bool
    let isPinned: Bool
    let isActive: Bool
    var horizontalPadding: CGFloat = 10
    var innerPadding: CGFloat = 8

    var body: some View {
        HStack(spacing: 4) {

            SidebarTabIcon(
                tab: tab,
                faviconService: faviconService
            )
            .modifier(SubtleWiggleModifier(
                isReorderingEnabled: isReorderingEnabled,
                isWiggling: isWiggling
            ))

            Text(tab.pageTitle)
                .font(.body)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.leading, 4)
                .modifier(SubtleWiggleModifier(
                    isReorderingEnabled: isReorderingEnabled,
                    isWiggling: isWiggling
                ))


            Spacer()

            if tab.isPrivate {
                incognitoIcon
            }

            if !isPinned && tabManager.canCloseTab {
                xmark
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
        .padding(.horizontal, innerPadding)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isActive ? .white.opacity(0.08) : .clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if !isReorderingEnabled {
                withAnimation(.easeInOut(duration: 0.15)) {
                    tabManager.switchTo(tab)
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
    }

    private var incognitoIcon: some View {
        Image(systemName: "eye.slash.fill")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Private tab")
    }

    private var xmark: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                tabManager.close(tab: tab)
            }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white.opacity(0.4))
                .frame(width: 18, height: 18)
                .background(.white.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
    }
}

private struct SidebarTabIcon: View {

    let tab: WebViewModel
    @Bindable var faviconService: FaviconService

    var body: some View {
        if !tab.isPrivate, let favicon = faviconService.favicon(
            for: tab.currentURL,
            declaredAt: tab.faviconURL
        ) {
            Image(uiImage: favicon)
                .resizable()
                .frame(width: 35, height: 35)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.green.opacity(0.5))
                .frame(width: 35, height: 35)
                .overlay {
                    Image(systemName: tab.isPrivate ? "eye.slash" : "questionmark")
                        .font(.system(size: 14))
                }
        }

    }
}
