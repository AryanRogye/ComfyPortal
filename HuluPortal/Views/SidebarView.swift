//
//  SidebarView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

struct SidebarView: View {

    @Bindable var tabManager: TabManager
    let sidebarWidth: CGFloat = 250

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack {
                        ForEach(Array(tabManager.tabs.enumerated()), id: \.element.id) { index, tab in
                            TabButton(tab: tab, tabManager: tabManager, index: index)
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
    let index: Int

    var isActive: Bool {
        index == tabManager.activeTabIndex
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(tab.pageTitle)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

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
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isActive ? .white.opacity(0.14) : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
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
