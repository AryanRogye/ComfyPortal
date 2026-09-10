//
//  SidebarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import WebKit

struct SidebarView: View {

    @Binding var showSidebar: Bool
    @Binding var showIntelligence: Bool
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    let sidebarWidth: CGFloat = 300
    @State var isReorderingEnabled = false
    /// This is used for the UI to indicate if something is shaking or not
    @State private var isWiggling = false

    @State private var showRenameGroupAlert = false
    @State private var groupName = ""
    @State private var groupRenaming: TabGroup?

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                ScrollView(.vertical, showsIndicators: false) {
                    SidebarTabs(
                        tabManager: tabManager,
                        faviconService: faviconService,
                        showRenameGroupAlert: $showRenameGroupAlert,
                        groupName: $groupName,
                        groupRenaming: $groupRenaming,
                        isReorderingEnabled: isReorderingEnabled,
                        isWiggling: isWiggling
                    )
                }

                SidebarBottomRow(
                    tabManager: tabManager,
                    showSidebar: $showSidebar,
                    showIntelligence: $showIntelligence,
                    isReorderingEnabled: $isReorderingEnabled,
                    isWiggling: isWiggling,
                    proxy: proxy
                )
            }
        }
        .frame(width: sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .alert("Change Group Name", isPresented: $showRenameGroupAlert) {
            TextField("Group Name", text: $groupName)

            Button("Cancel", role: .cancel) {
                groupName = ""
            }

            Button("Rename") {
                if let groupRenaming {
                    tabManager.renameGroup(groupRenaming, to: groupName)
                }
                self.groupRenaming = nil
                groupName = ""
            }
        } message: {
            Text("Enter a new name for the tab group.")
        }
        .onChange(of: isReorderingEnabled) { oldValue, newValue in
            if newValue {
                isWiggling = true
            } else {
                isWiggling = false
            }
        }
    }
}
