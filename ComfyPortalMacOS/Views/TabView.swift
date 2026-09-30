//
//  TabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

struct TabView: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Environment(WindowCoordinator.self) var windowCoordinator

    var body: some View {
        HStack {
            Rectangle()
                .fill(.secondary.opacity(0.3))
                .frame(width: 1, height: 50)
                .padding(.leading, 90)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(tabManager.tabs) { tab in
                        Button(action: { tabManager.switchTo(tab: tab)}) {
                            HStack {
                                SidebarTabIcon(tab: tab.webViewModel, faviconService: faviconService)
                                Text(tab.webViewModel.pageTitle)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Spacer()
                                Button(action: { tabManager.closeTab(tab: tab) }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 22, height: 22)
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .disabled(tabManager.tabs.count == 1)
                            }
                            .frame(maxWidth: 180)
                            .frame(height: 35)
                            .padding(.horizontal, 8)
                            .background {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.ultraThickMaterial)
                            }
                        }
                        .buttonStyle(.plain)
                    }


                    Button(action: {
                        tabManager.addTab(switchTo: true)
                    }) {
                        Image(systemName: "plus")
                            .frame(width: 35, height: 35)
                            .background {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.ultraThickMaterial)
                            }
                    }
                    .buttonStyle(.plain)
                }
            }

            if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook") {
                Button {
                    windowCoordinator.showWindow(
                        id: UUID().uuidString,
                        title: "Outlook Controller",
                        content: OutlookControllerView(tab: activeTab)
                    )
                } label: {
                    Image("ai")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                .padding(.trailing)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
        .background {
            VisualEffectView()
        }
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
                        .font(.system(size: 14))
                }
        }

    }
}

#Preview {
    TabView(tabManager: TabManager(), faviconService: FaviconService())
}
