//
//  AppLogsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import LoggingCore
import AppKit

struct AppLogsView: View {

    @Environment(LoggingCore.self) private var loggingCore
    @State private var searchText = ""
    @State private var errorsOnly = false

    @State private var selectedDate: Date?

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedDate) {
                ForEach(loggingCore.userLogs.keys.sorted(by: >), id: \.self) { date in
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                }
            }
        } detail: {
            if let selectedDate {
                if let logs = loggingCore.userLogs[selectedDate] {
                    List(logs) { entry in
                        AppLogRow(entry: entry)
                    }
                    .listStyle(.inset)
                }
            }
        }
        .frame(minWidth: 600, minHeight: 400)
        .navigationTitle("App Logs")
        .searchable(text: $searchText, prompt: "Search messages or categories")
        .toolbar {
            ToolbarItem {
                Toggle("Errors Only", isOn: $errorsOnly)
                    .help("Show only errors and faults")
            }
            ToolbarItem {
                Button("Copy Logs", systemImage: "doc.on.doc") {
                    /// TODO
                }
                .help("Copy the currently filtered logs")
            }
        }
        .onAppear {
            loggingCore.loadLogs()
        }
    }
}

//struct AppLogsView: View {
//
//    @Environment(LoggingCore.self) private var loggingCore
//    @State private var searchText = ""
//    @State private var errorsOnly = false
//
//    private var filteredLogs: [LogEntry] {
//        loggingCore.logs.filter { entry in
//            (!errorsOnly || entry.level == .error || entry.level == .fault)
//                && (searchText.isEmpty
//                    || entry.message.localizedStandardContains(searchText)
//                    || entry.category.localizedStandardContains(searchText))
//        }
//    }
//
//    var body: some View {
//        let entries = filteredLogs
//
//        VStack(spacing: 0) {
//            if entries.isEmpty {
//                ContentUnavailableView(
//                    searchText.isEmpty && !errorsOnly ? "No Logs Yet" : "No Matching Logs",
//                    systemImage: "doc.text.magnifyingglass",
//                    description: Text(
//                        searchText.isEmpty && !errorsOnly
//                            ? "Enable App Logging in Settings. New app messages will appear here instantly."
//                            : "Try a different search or turn off the errors filter."
//                    )
//                )
//                .frame(maxWidth: .infinity, maxHeight: .infinity)
//            } else {
//                List(entries) { entry in
//                    AppLogRow(entry: entry)
//                }
//                .listStyle(.inset)
//            }
//
//            Divider()
//
//            HStack {
//                Text("\(entries.count) of \(loggingCore.logs.count) logs")
//                Spacer()
//                Text("Live · Latest 2,000 entries")
//            }
//            .font(.caption)
//            .foregroundStyle(.secondary)
//            .padding(12)
//        }
//        .frame(minWidth: 600, minHeight: 400)
//        .navigationTitle("App Logs")
//        .searchable(text: $searchText, prompt: "Search messages or categories")
//        .toolbar {
//            ToolbarItem {
//                Toggle("Errors Only", isOn: $errorsOnly)
//                    .help("Show only errors and faults")
//            }
//            ToolbarItem {
//                Button("Copy Logs", systemImage: "doc.on.doc") {
//                    let text = entries.map { entry in
//                        "\(entry.date.formatted(.iso8601)) [\(entry.levelName)] [\(entry.category)] \(entry.message)"
//                    }.joined(separator: "\n")
//                    NSPasteboard.general.clearContents()
//                    NSPasteboard.general.setString(text, forType: .string)
//                }
//                .disabled(entries.isEmpty)
//                .help("Copy the currently filtered logs")
//            }
//        }
//    }
//}

private struct AppLogRow: View {
    let entry: LogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(entry.date, format: .dateTime.hour().minute().second())
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Text(entry.levelName)
                    .fontWeight(.semibold)
                    .foregroundStyle(entry.levelColor)
                Text(entry.category)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .font(.caption)

            Text(entry.message)
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6)
    }
}

private extension LogEntry {
    var levelName: String {
        switch level {
        case .debug: "Debug"
        case .info: "Info"
        case .notice: "Notice"
        case .error: "Error"
        case .fault: "Fault"
        }
    }

    var levelColor: Color {
        switch level {
        case .error, .fault: .red
        case .debug: .secondary
        case .info: .blue
        default: .primary
        }
    }
}
