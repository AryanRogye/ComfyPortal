//
//  HistoryView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/14/26.
//

import SwiftUI
import SearchAutoComplete

struct HistoryView: View {

    @Environment(SearchCoordinator.self) private var searchCoordinator
    @Environment(FaviconService.self) private var faviconService

    @State private var recordsByDate: [RecordDate] = []
    @State private var idExpanded: [Date: Bool] = [:]
    @State private var isLoading: Bool = false

    @State private var selectedRecords: [HistoryRecord] = []
    @State private var shouldShowDeleteAlert = false
    @State private var shouldClearAllHistoryAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack {
                    ForEach(recordsByDate) { record in
                        LazyVStack(alignment: .leading, spacing: 8) {
                            let isExpanded = idExpanded[record.id] ?? true

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .center) {
                                    /// Date Header
                                    Text(record.date.formatted(date: .abbreviated, time: .omitted))
                                        .foregroundStyle(.secondary)
                                        .font(.headline)
                                        .fontWeight(.medium)

                                    Spacer()

                                    /// Chevron
                                    Image(systemName: "chevron.right")
                                        .rotationEffect(.degrees(
                                            isExpanded ? 90 : 0
                                        ))
                                        .animation(.spring, value: isExpanded)
                                        .foregroundStyle(.secondary)
                                        .font(.system(size: 9))
                                        .fontWeight(.semibold)
                                }
                                .contentShape(.rect)
                                .onTapGesture {
                                    idExpanded[record.id] = !idExpanded[record.id, default: true]
                                }

                                /// Divider
                                Divider()
                            }

                            if isExpanded {
                                LazyVStack(spacing: 0) {
                                    ForEach(record.historyRecord) { history in
                                        let isSelected = selectedRecords.contains(where: { $0.id == history.id })
                                        HStack(alignment: .center) {
                                            Group {
                                                if let url = URL(string: history.normalizedURL), let image = faviconService.favicon(for: url, declaredAt: nil) {
                                                    Image(nsImage: image)
                                                        .resizable()
                                                } else {
                                                    Image(systemName: "globe")
                                                        .resizable()
                                                }
                                            }
                                            .frame(width: 20, height: 20)

                                            Text(history.displayTitle)
                                                .lineLimit(1)
                                                .font(.body)
                                                .fontWeight(.medium)

                                            Spacer()

                                            Text(history.lastVisitedAt, format: .dateTime.hour().minute())
                                                .font(.caption)
                                                .foregroundStyle(.secondary)

                                        }
                                        .padding(4)
                                        .background(isSelected ? Color.accentColor.opacity(0.1) : .clear,in: .rect)
                                        .contentShape(.rect)
                                        .onTapGesture {
                                            if isSelected {
                                                selectedRecords.removeAll(where: { $0.id == history.id })
                                            } else {
                                                selectedRecords.append(history)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
            .task {
                loadHistory()
            }
            .onAppear {
                loadHistory()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !selectedRecords.isEmpty {
                        Button {
                            selectedRecords = []
                        } label: {
                            Text("Deselect All \(selectedRecords.count)")
                        }
                    }
                }
                ToolbarItem(placement: .destructiveAction) {
                    if !selectedRecords.isEmpty {
                        Button {
                            shouldShowDeleteAlert = true
                        } label: {
                            Image(systemName: "trash")
                        }
                    } else {
                        Button {
                            shouldClearAllHistoryAlert = true
                        } label: {
                            Text("Clear All History")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        loadHistory()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                }
            }
            .alert(
                "Clear All History?",
                isPresented: $shouldClearAllHistoryAlert
            ) {
                Button("Cancel", role: .cancel) {}

                Button("Clear", role: .destructive) {
                    deleteAllRecords()
                }
            } message: {
                Text("This action cannot be undone.")
            }
            .alert(
                "Delete \(selectedRecords.count) history records?",
                isPresented: $shouldShowDeleteAlert
            ) {
                Button("Cancel", role: .cancel) {}

                Button("Delete", role: .destructive) {
                    deleteSelectedRecords()
                }
            } message: {
                Text("This action cannot be undone.")
            }
        }
    }

    struct RecordDate: Identifiable, Hashable {
        var id: Date { date }

        let date: Date
        let historyRecord: [HistoryRecord]
    }

    private func deleteAllRecords() {
        Task {
            for record in recordsByDate.map(\.historyRecord).flatMap { $0 } {
                await searchCoordinator.historyStore.deleteRecord(record)
            }
            loadHistory()
        }
    }

    private func deleteSelectedRecords() {
        Task {
            for record in selectedRecords {
                await searchCoordinator.historyStore.deleteRecord(record)
            }
            selectedRecords.removeAll()
            loadHistory()
        }
    }

    private func loadHistory() {
        if isLoading { return }
        isLoading = true
        Task {
            defer{ isLoading = false }

            let result = await searchCoordinator.historyStore.recordsByURL
                .values
                .sorted { $0.lastVisitedAt > $1.lastVisitedAt }

            let calendar = Calendar.current
            let groupedByDay = Dictionary(grouping: result) { record in
                calendar.startOfDay(for: record.lastVisitedAt)
            }

            recordsByDate = groupedByDay
                .map { RecordDate(date: $0.key, historyRecord: $0.value) }
                .sorted { $0.date > $1.date }

            for record in recordsByDate {
                idExpanded[record.id] = true
            }
        }
    }
}


#Preview {

    @Previewable @State var searchCoordinator = SearchCoordinator()
    @Previewable @State var faviconService = FaviconService()

    HistoryView()
        .environment(searchCoordinator)
        .environment(faviconService)
}
