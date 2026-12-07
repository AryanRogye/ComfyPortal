//
//  ComfyPortalRoot.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

struct ComfyPortalRoot: View {

    @Environment(\.colorScheme) private var colorScheme

    private var windowBackground: Color {
        if let currentTab = tabManager.activeRawTab, currentTab.isPrivate {
            return Constants.Theme(colorScheme).privateWindowBackground
        }
        return Constants.Theme(colorScheme).windowBackground
    }

    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var passwordManager: PasswordManager
    @Bindable var faviconService: FaviconService
    @Bindable var blockStatsStore: BlockStatsStore
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var defaultsManager: DefaultsManager
    @Bindable var updateController: UpdateController
    @Bindable var whatsNewManager: WhatsNewManager
    @State private var notesManager = NotesManager()

    private var selectedMaterial: NSVisualEffectView.Material {
        if colorScheme == .dark {
            .dark
        } else {
            .light
        }
    }
    private var opacity: CGFloat {
        if colorScheme == .dark {
            0.80
        } else {
            0.5
        }
    }

    var body: some View {
        ZStack {
            VisualEffectView(material: selectedMaterial, blendingMode: .behindWindow)
                .ignoresSafeArea()

            windowBackground
                .opacity(opacity)
                .ignoresSafeArea()

            ComfyPortalView(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                defaultsManager: defaultsManager,
                passwordManager: passwordManager,
                faviconService: faviconService,
                blockStatsStore: blockStatsStore,
                notesManager: notesManager,
                webDownloadManager: webDownloadManager,
                whatsNewManager: whatsNewManager
            )
            .clipShape(.rect(cornerRadius: 12))
            .padding(4)
            .allowsHitTesting(!tabManager.tabSwitcher.isTabSwitcherShown)

            BackgroundAgentTabIndicator(
                tabManager: tabManager,
                tabsBeingWorkedOnInBackground: tabManager.tabsBeingWorkedOnInBackground
            )

            ComfyPortalUpdateView(updateController: updateController)

            if comfyPortalVM.onTriggeredFeedbackInApp {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        comfyPortalVM.onTriggeredFeedbackInApp = false
                    }

                SubmitFeedbackView()
                    .frame(width: 600, height: 600)
                    .background(.regularMaterial)
                    .clipShape(.rect(cornerRadius: 16))
                    .shadow(radius: 20)
            }

            if tabManager.tabSwitcher.isTabSwitcherShown {
                TabSwitcherView(tabManager: tabManager)
            }

            if comfyPortalVM.isRequestingQuit {
                Color.black.opacity(0.4).ignoresSafeArea()
                QuitView(
                    comfyPortalVM: comfyPortalVM,
                    defaultsManager: defaultsManager,
                )
            }
        }
        .ignoresSafeArea(edges: .top)
        .windowTitlebarArea(
            moveRight: 7,
            moveDown: 11,
            shouldShowContent: .constant(true),
            shouldHideTrafficLights: !comfyPortalVM.isTabBarShowing,
            content: { }
        )
        .windowSharingIndicatorFollowsTrafficLights(
            moveRight: 11,
            moveDown: 15
        )
    }
}

#Preview {

    @Previewable @State var tabManager = TabManager()
    @Previewable @State var comfyPortalVM = ComfyPortalViewModel()
    @Previewable @State var faviconService = FaviconService()
    @Previewable @State var passwordManager = PasswordManager()
    @Previewable @State var webDownloadManager = WebDownloadManager()
    @Previewable @State var updateController = UpdateController()
    @Previewable @State var defaultsManager = DefaultsManager()
    @Previewable @State var blockStatsStore = BlockStatsStore()
    @Previewable @State var whatsNewManager = WhatsNewManager()

    ComfyPortalRoot(
        tabManager: tabManager,
        comfyPortalVM: comfyPortalVM,
        passwordManager: passwordManager,
        faviconService: faviconService,
        blockStatsStore: blockStatsStore,
        webDownloadManager: webDownloadManager,
        defaultsManager: defaultsManager,
        updateController: updateController,
        whatsNewManager: whatsNewManager
    )
}
