//
//  ComfyPortalRoot.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

struct ComfyPortalRoot: View {

    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var passwordManager: PasswordManager
    @Bindable var faviconService: FaviconService

    var body: some View {
        ZStack {
            Color(hex: "#EBEBEB")!
            ComfyPortalView(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                faviconService: faviconService
            )
            .clipShape(.rect(cornerRadius: 12))
            .padding(6)
        }
        .ignoresSafeArea(edges: .top)
        .windowTitlebarArea(
            moveRight: 11,
            moveDown: 18,
            shouldShowContent: .constant(true),
            shouldHideTrafficLights: !comfyPortalVM.isTabBarShowing,
            content: { }
        )
    }
}

#Preview {

    @Previewable @State var tabManager = TabManager()
    @Previewable @State var comfyPortalVM = ComfyPortalViewModel()
    @Previewable @State var faviconService = FaviconService()
    @Previewable @State var passwordManager = PasswordManager()
    @Previewable @State var windowCoordinator = WindowCoordinator()

    ComfyPortalRoot(
        tabManager: tabManager,
        comfyPortalVM: comfyPortalVM,
        passwordManager: passwordManager,
        faviconService: faviconService
    )
    .environment(windowCoordinator)
}
