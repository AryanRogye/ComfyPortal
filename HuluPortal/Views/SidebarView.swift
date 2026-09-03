//
//  SidebarView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import WebKit

struct SidebarView: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    let sidebarWidth: CGFloat = 250

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack {
                        ForEach(Array(tabManager.tabs.enumerated()), id: \.element.id) { index, tab in
                            TabButton(
                                tab: tab,
                                tabManager: tabManager,
                                faviconService: faviconService,
                                index: index
                            )
                            .id(tab.id)
                        }
                    }
                }

                HStack {
                    Button {
                        tabManager.addTab()
                        if let last = tabManager.tabs.last {
                            withAnimation { proxy.scrollTo(last.id) }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color.green.opacity(0.5), lineWidth: 1)
                            )
                    }

                    NavigationLink {
                        SettingsView(tabManager: tabManager)
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color.green.opacity(0.5), lineWidth: 1)
                            )
                    }
                }
                .padding(.horizontal)
            }
        }
        .frame(width: sidebarWidth) // Only expand vertically now
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
    }
}

private struct TabButton: View {

    @ObservedObject var tab: WebViewModel
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let index: Int

    var isActive: Bool {
        index == tabManager.activeTabIndex
    }

    var body: some View {
        HStack(spacing: 4) {
            if let favicon = faviconService.favicon(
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
                        Image(systemName: "questionmark")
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

            if tabManager.tabs.count > 1 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        tabManager.closeTab(at: index)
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
                .strokeBorder(Color.green.opacity(0.5), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) {
                tabManager.switchTo(index)
            }
        }
        .padding(.horizontal, 10)
    }
}
