//
//  TaskManagerView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import SwiftUI

private struct TaskManagerInfo: Identifiable {
    var id: UUID
    var title: String
    var pid: pid_t?
    var memory: Double?
    var threadCount: Int?
    var cpu: Double?
    var isFrozen: Bool
}

struct TaskManagerView: View {

    @Bindable var tabManager: TabManager

    private var infos: [TaskManagerInfo] {
        regularTabs + pinnedTabs + splitTabs
    }

    private var regularTabs: [TaskManagerInfo] {
        tabManager.tabs.map { tab in
            TaskManagerInfo.init(
                id: tab.id,
                title: tab.webViewModel.pageTitle,
                pid: tab.webViewModel.pid,
                memory: tab.webViewModel.memory,
                threadCount: tab.webViewModel.threadCount,
                cpu: tab.webViewModel.cpu,
                isFrozen: tab.webViewModel.isFrozen || tab.webViewModel.pid == nil
            )
        }
    }

    private var pinnedTabs: [TaskManagerInfo] {
        tabManager.allPinnedTabs.map { tab in
            TaskManagerInfo.init(
                id: tab.id,
                title: tab.webViewModel.pageTitle,
                pid: tab.webViewModel.pid,
                memory: tab.webViewModel.memory,
                threadCount: tab.webViewModel.threadCount,
                cpu: tab.webViewModel.cpu,
                isFrozen: tab.webViewModel.isFrozen || tab.webViewModel.pid == nil
            )
        }
    }

    private var splitTabs: [TaskManagerInfo] {
        tabManager.tabs.compactMap { tab in
            guard let split = tab.split else { return nil }

            return TaskManagerInfo(
                id: split.webViewModel.id,
                title: split.webViewModel.pageTitle,
                pid: split.webViewModel.pid,
                memory: split.webViewModel.memory,
                threadCount: split.webViewModel.threadCount,
                cpu: split.webViewModel.cpu,
                isFrozen: split.webViewModel.isFrozen
                || split.webViewModel.pid == nil
            )
        }
    }

    var body: some View {
        Table(infos) {
            TableColumn("Name") { info in
                Text(info.title)
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }
            TableColumn("PID") { info in
                Text(info.pid.map(String.init) ?? "N/A")
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }

            TableColumn("CPU") { info in
                Text(info.cpu.map { String(format: "%.1f%%", $0) } ?? "N/A")
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }

            TableColumn("Memory") { info in
                Text(info.memory.map { String(format: "%.1f MB", $0) } ?? "N/A")
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }

            TableColumn("Threads") { info in
                Text(info.threadCount.map(String.init) ?? "N/A")
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }

            TableColumn("Status") { info in
                Text(info.isFrozen ? "Frozen" : "Running")
                    .foregroundStyle(info.isFrozen ? .secondary : .primary)
            }
        }
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}
