//
//  SidebarBottomRow.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct SidebarBottomRow: View {

    @Environment(PasskeyService.self) var passkeyService
    @Environment(DefaultsManager.self) var defaultsManager

    @Bindable var tabManager: TabManager
    @Binding var showSidebar: Bool
    @Binding var showIntelligence: Bool
    @Binding var isReorderingEnabled: Bool

    let isWiggling: Bool
    let proxy: ScrollViewProxy

    var body: some View {
        HStack(spacing: 8) {
            addTabButton

            reorderTabsButton

            privateTabButton

            aiButton

            settingsButton
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var addTabButton: some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                tabManager.addTab()

                if let last = tabManager.tabs.last {
                    withAnimation {
                        proxy.scrollTo(last.id)
                    }
                }

                showSidebar = false
            } label: {
                Image(systemName: "plus")
            }
        }
    }

    private var reorderTabsButton: some View {
        SidebarBottomButton {
            isReorderingEnabled.toggle()
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .rotationEffect(
                    .degrees(!isReorderingEnabled ? 0 : isWiggling ? -5 : 5)
                )
                .modifier(WiggleModifier(
                    isReorderingEnabled: isReorderingEnabled,
                    isWiggling: isWiggling
                ))
        }
    }

    @ViewBuilder
    private var privateTabButton: some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                let tab = tabManager.addTab(isPrivate: true)
                withAnimation { proxy.scrollTo(tab.id) }
            } label: {
                Image(systemName: "eye.slash")
                    .accessibilityLabel("New private tab")
            }
        }
    }

    @ViewBuilder
    private var aiButton: some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                showIntelligence.toggle()
            } label: {
                Image(systemName: "apple.intelligence")
            }
        }
    }

    @ViewBuilder
    private var settingsButton: some View {
        if !isReorderingEnabled {
            NavigationLink {
                SettingsView(tabManager: tabManager)
                    .environment(passkeyService)
                    .environment(defaultsManager)
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        .white.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(
                                .white.opacity(0.2),
                                lineWidth: 1
                            )
                    }
            }
            .buttonStyle(.plain)
        }
    }

}

private struct SidebarBottomButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    .white.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            .white.opacity(0.2),
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
    }
}
