//
//  PortalView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import PhotosUI
import WebKit

/// Main screen: full-bleed web view + tab bar + navigation toolbar.
struct PortalView: View {

    @State private var passkeyService = PasskeyService()
    @State private var faviconService = FaviconService()
    @State private var tabManager = TabManager()
    @State private var defaultsManager = DefaultsManager()

    @State private var showSidebar = false
    @State private var showAdvancedVideo = false
    @AppStorage("ShowIntelligence") private var showIntelligence = false

    @Environment(\.scenePhase) private var scenePhase

    @State private var imageToSave: UIImage?
    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                PortalContainer(showSidebar: $showSidebar) {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea()

                    /// Main Content Here
                    VStack(spacing: 0) {
                        /// Top Bar
                        TopBar(
                            tabManager: tabManager,
                            showSidebar: $showSidebar,
                            showAdvancedVideo: $showAdvancedVideo,
                            onScreenshot: onScreenshot
                        )
                        .environment(defaultsManager)

                        /// Web View
                        BrowserSplitLayout {
                            if let activeTab = tabManager.activeTab {
                                BrowserContentView(
                                    tab: activeTab,
                                    showAdvancedVideo: showAdvancedVideo
                                )

                                if let splitTab = tabManager.splitTab {
                                    BrowserContentView(
                                        tab: splitTab,
                                        showAdvancedVideo: showAdvancedVideo
                                    )
                                }
                            }
                        }
                    }
                } sidebar: {
                    SidebarView(
                        showSidebar: $showSidebar,
                        showIntelligence: $showIntelligence,
                        tabManager: tabManager,
                        faviconService: faviconService
                    )
                    .environment(passkeyService)
                    .environment(defaultsManager)
                }
                if showIntelligence, let activeTab = tabManager.activeTab {
                    IntelligenceView(currentTab: activeTab)
                }
            }

            if let imageToSave {
                SavePhotosUI(
                    imageToSave: imageToSave,
                    error: $error,
                    showError: $showError,
                    onFinished: { self.imageToSave = nil }
                )
            }
        }
        .onChange(of: tabManager.splitTabID) { _, newValue in
            /// if we dont have a split value set dont show a video player
            if newValue == nil {
                showAdvancedVideo = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                passkeyService.refreshAuthorizationState()
            case .background:
                tabManager.saveTabs()
            default:
                break
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }

    private func onScreenshot(_ preference: SearchPreference) {
        switch preference {
        case .activeTab:
            tabManager.activeTab?.webView.takeSnapshot(with: .none, completionHandler: save)
        case .splitTab:
            tabManager.splitTab?.webView.takeSnapshot(with: .none, completionHandler: save)
        }
    }

    private func save(_ image: UIImage?, error: (any Error)?) {
        if let error {
            self.error = error.localizedDescription
            self.showError = true
            return
        }
        guard let image else {
            self.error = "No image to save."
            self.showError = true
            return
        }

        self.imageToSave = image
    }
}
