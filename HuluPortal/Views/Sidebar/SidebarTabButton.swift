//
//  SidebarTabButton.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

struct SidebarTabButton: View {

    @Bindable var tab: WebViewModel
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let isPinned: Bool
    let isActive: Bool
    var horizontalPadding: CGFloat = 10

    var body: some View {
        HStack(spacing: 4) {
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

            Text(tab.pageTitle)
                .font(.system(size: 22, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.leading, 4)

            Spacer()

            if tab.isPrivate {
                Image(systemName: "eye.slash.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Private tab")
            }

            if isPinned {
                Image(systemName: "pin.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
                    .accessibilityLabel("Pinned tab")
            }

            if !isPinned && tabManager.canCloseTab {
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
        .padding(.horizontal, 8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isActive ? .white.opacity(0.14) : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isActive ? Color.green.opacity(0.5) : .clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) {
                tabManager.switchTo(tab)
            }
        }
        .padding(.horizontal, horizontalPadding)
    }
}
