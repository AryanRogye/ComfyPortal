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

    @Environment(\.colorScheme) private var colorScheme

    /// Surface the favicon is actually drawn on. Only the active tab sits on
    /// `backgroundColor` (the page color); inactive tabs sit on the bar, so
    /// they follow the app appearance. This picks GitHub's dark icon in dark mode.
    private var iconSurfaceColor: Color? {
        guard backgroundColor != nil else { return nil }
        if isActive { return backgroundColor }
        return colorScheme == .dark ? .black : .white
    }

    private var iconColor: Color {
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
                            width: 15,
                            faviconService: faviconService,
                            backgroundColor: iconSurfaceColor,
                            useColorOnTabIcon: useColorOnTabIcon
                        )
                    } else if geometry.size.width == 0 {
                        Circle()
                            .fill(.secondary)
                            .frame(width: 4, height: 4)
                    } else {
                        TabIcon(
                            tab: tab.webViewModel,
                            width: geometry.size.width,
                            faviconService: faviconService,
                            backgroundColor: iconSurfaceColor,
                            useColorOnTabIcon: useColorOnTabIcon
                        )
                    }
                } else {
                    expandedTab(tab, width: 15)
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

    private func expandedTab(_ tab: any Tab, width: CGFloat) -> some View {
        HStack(alignment: .center) {
            TabIcon(
                tab: tab.webViewModel,
                width: width,
                faviconService: faviconService,
                backgroundColor: iconSurfaceColor,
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
    let width: CGFloat
    @Bindable var faviconService: FaviconService
    var backgroundColor: Color? = nil
    var useColorOnTabIcon: Bool = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if tab.isShowingNewTabPage || tab.isShowingWhatsNewPage {
                Group {
                    if tab.isPrivate {
                        Image("ComfyPortalPrivateIcon")
                            .resizable()
                    } else {
                        Image("ComfyPortalIcon")
                            .resizable()
                    }
                }
                .frame(width: width, height: width)
            } else if !tab.isPrivate, let favicon = faviconService.favicon(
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
                Group {
                    if tab.isPrivate {
                        Image("ComfyPortalPrivateIcon")
                            .resizable()
                    } else {
                        Image("ComfyPortalIcon")
                            .resizable()
                    }
                }
                .frame(width: 15, height: 15)
            }

            if tab.badgeCount > 0 {
                Text(tab.badgeCount > 99 ? "99+" : "\(tab.badgeCount)")
                    .font(.system(size: 9, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 1)
                    .frame(minWidth: 12, minHeight: 12)
                    .background(.red, in: Capsule())
                    .fixedSize()
                    .offset(x: 7, y: -5)
                    .allowsHitTesting(false)
            }
        }
    }
}

#Preview {

    @Previewable @State var vm = WebViewModel(
        services: .init(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        ),
        profile: .init(id: UUID(), name: "Default", isDefault: true)
    )

    TabIcon(
        tab: vm,
        width: 200,
        faviconService: FaviconService(),
    )
    .frame(width: 200, height: 50)
    .task {
        vm.loadHome()
        vm.badgeCount = 30
    }
}
