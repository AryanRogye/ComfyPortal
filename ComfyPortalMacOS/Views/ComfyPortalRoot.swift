//
//  ComfyPortalRoot.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults
import LoggingCore

struct ComfyPortalRoot: View {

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

    var body: some View {
        ZStack {
            WindowBackgroundView(isPrivate: tabManager.activeRawTab?.isPrivate == true)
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

            DebugLogsOnWindow(defaultsManager: defaultsManager)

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

// MARK: - Window Background
/// The app's blurred background: whatever is behind the window, with a tint on top.
/// Shared by the window itself and the notes panel so they always match.
struct WindowBackgroundView: View {

    @Environment(\.colorScheme) private var colorScheme
    let isPrivate: Bool

    @diagnose(DeprecatedDeclaration, as: ignored)
    var body: some View {
        let theme = Constants.Theme(colorScheme)

        ZStack {
            VisualEffectView(
                material: colorScheme == .dark ? .dark : .light,
                blendingMode: .behindWindow
            )
            (isPrivate ? theme.privateWindowBackground : theme.windowBackground)
                .opacity(colorScheme == .dark ? 0.80 : 0.5)
        }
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

private struct DebugLogsOnWindow: View {

    @Bindable private var loggingCore = LoggingCore.shared
    @Bindable var defaultsManager: DefaultsManager

    let count: Int = 20

    var body: some View {
        #if DEBUG
        if defaultsManager.showLogsOnWindow {
            /// Last few entries from today's log, newest at the bottom.
            let todayLogs = loggingCore.userLogs.first { Calendar.current.isDateInToday($0.key) }?.value ?? []
            VStack(alignment: .leading, spacing: 2) {
                ForEach(todayLogs.suffix(count)) { entry in
                    Text("[\(entry.category)] \(entry.message)")
                        .lineLimit(1)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                }
            }
            .padding(6)
            .frame(maxWidth: 600, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
            .background(.black.opacity(0.6), in: .rect(cornerRadius: 6))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(12)
            .allowsHitTesting(false)
            .opacity(todayLogs.isEmpty ? 0 : 1)
            .onAppear { loggingCore.loadLogs() }
            .overlay(alignment: .bottomLeading) {
                Button("Copy") {
                    let together = todayLogs.suffix(count).map { "\($0.category): \($0.message)" }.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(together, forType: .string)
                }
            }
        } else {
            EmptyView()
        }
        #else
        EmptyView()
        #endif
    }
}
