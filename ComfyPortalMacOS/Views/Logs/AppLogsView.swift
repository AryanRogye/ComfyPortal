//
//  AppLogsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import AppKit
import LoggingCore
import SwiftUI

struct AppLogsView: View {
    @Environment(LoggingCore.self) private var loggingCore
    @State private var selectedDate: Date?
    @State private var searchText = ""
    @State private var errorsOnly = false
    @State private var copiedLogs = false

    var body: some View {
        let logsByDay = loggingCore.userLogs
        let days = logsByDay.keys.sorted(by: >)
        let day = selectedDate ?? days.first
        let entries = day.flatMap { logsByDay[$0] } ?? []
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let visibleEntries = query.isEmpty && !errorsOnly
            ? entries
            : entries.filter { $0.matchesLogFilter(query: query, errorsOnly: errorsOnly) }

        NavigationSplitView {
            List(selection: $selectedDate) {
                Section("Dates") {
                    ForEach(days, id: \.self) { day in
                        HStack(spacing: 8) {
                            Text(day, format: .dateTime.month(.abbreviated).day().year())
                            Spacer(minLength: 4)
                            Text(logsByDay[day, default: []].count, format: .number)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        .tag(day)
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 178, ideal: 198)
        } detail: {
            AppLogEntriesView(
                day: day,
                entries: visibleEntries,
                totalCount: entries.count
            )
            .searchable(text: $searchText, placement: .toolbar, prompt: "Search this day")
            .toolbar {
                ToolbarItem {
                    Toggle(isOn: $errorsOnly) {
                        Label("Errors Only", systemImage: "line.3.horizontal.decrease")
                    }
                    .accessibilityIdentifier("appLogs.errorsOnly")
                    .help("Show only errors and faults")
                }
                ToolbarItemGroup {
                    Button("Refresh Logs", systemImage: "arrow.clockwise") {
                        loggingCore.loadLogs()
                    }
                    .help("Read the latest entries from disk")

                    Button(copiedLogs ? "Copied" : "Copy Logs", systemImage: copiedLogs ? "checkmark" : "doc.on.doc") {
                        let message = visibleEntries.reversed().map(\.logClipboardLine).joined(separator: "\n")
                        NSPasteboard.general.clearContents()
                        copiedLogs = NSPasteboard.general.setString(message, forType: .string)
                    }
                    .disabled(visibleEntries.isEmpty)
                    .accessibilityIdentifier("appLogs.copy")
                    .help("Copy the entries shown for this day")
                }
            }
        }
        .navigationTitle("App Logs")
        .frame(minWidth: 680, minHeight: 440)
        .onAppear { loggingCore.loadLogs() }
        .onChange(of: days, initial: true) {
            if let selectedDate, days.contains(selectedDate) { return }
            selectedDate = days.first
        }
        .onChange(of: selectedDate) { copiedLogs = false }
        .onChange(of: searchText) { copiedLogs = false }
        .onChange(of: errorsOnly) { copiedLogs = false }
        .onChange(of: entries.count) { copiedLogs = false }
    }
}

private struct AppLogEntriesView: View {
    let day: Date?
    let entries: [LogEntry]
    let totalCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let day {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(day, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Group {
                        if entries.count == totalCount {
                            Text("\(totalCount) entries")
                        } else {
                            Text("\(entries.count) of \(totalCount) entries")
                        }
                    }
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                Divider()
            }

            if day == nil {
                ContentUnavailableView(
                    "No App Logs",
                    systemImage: "list.bullet.rectangle",
                    description: Text("Turn on Enable App Logging in General settings to record new activity.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if entries.isEmpty {
                ContentUnavailableView(
                    "No Matching Logs",
                    systemImage: "magnifyingglass",
                    description: Text("Try a different search or turn off Errors Only.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                AppLogTimeline(entries: entries)
                    .id(day)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}

private struct AppLogTimeline: View {
    let entries: [LogEntry]
    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(entries.reversed()) { entry in
                    VStack(alignment: .leading, spacing: 0) {
                        AppLogRow(entry: entry)
                            .padding(.vertical, 10)
                        Divider()
                    }
                }
            }
            .padding(.horizontal, 22)
        }
        .scrollPosition($position)
        .accessibilityIdentifier("appLogs.entries")
    }
}

private struct AppLogRow: View {
    let entry: LogEntry
    @ScaledMetric(relativeTo: .caption) private var timestampWidth = 84.0

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(entry.date, format: .dateTime.hour().minute().second())
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: timestampWidth, alignment: .leading)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(entry.category)
                        .font(.caption.weight(.semibold))

                    Text(entry.level.rawValue.capitalized)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(entry.logLevelColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(entry.logLevelColor.opacity(0.10), in: Capsule())
                }

                Text(entry.message)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("\(entry.date, format: .dateTime.hour().minute().second()), \(entry.category), \(entry.level.rawValue.capitalized), \(entry.message)")
        )
    }
}

extension LogEntry {
    /// The visible list and clipboard use the same filter.
    func matchesLogFilter(query: String, errorsOnly: Bool) -> Bool {
        if errorsOnly, level != .error, level != .fault { return false }
        return query.isEmpty
            || category.localizedStandardContains(query)
            || message.localizedStandardContains(query)
    }

    var logClipboardLine: String {
        "\(date.formatted(.iso8601)) [\(level.rawValue)] [\(category)] \(message)"
    }

    fileprivate var logLevelColor: Color {
        switch level {
        case .error, .fault: .red
        case .info: .blue
        case .debug, .notice: .secondary
        }
    }
}
