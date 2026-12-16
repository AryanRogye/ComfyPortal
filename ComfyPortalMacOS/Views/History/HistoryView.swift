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

    @State private var historyPosition = ScrollPosition(idType: Date.self)

    var body: some View {
        ZStack(alignment: .trailing) {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack {
                    ForEach(recordsByDate) { record in
                        LazyVStack(alignment: .leading, spacing: 8) {
                            let isExpanded = idExpanded[record.id] ?? true

                            sectionHeader(record: record, isExpanded: isExpanded)

                            if isExpanded {
                                LazyVStack(spacing: 0) {
                                    ForEach(record.historyRecord) { history in
                                        let isSelected = selectedRecords.contains(where: { $0.id == history.id })
                                        recordRow(history: history, isSelected: isSelected)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id(record.id)
                    }
                }
                .scrollTargetLayout()
                .padding()
            }
            .scrollPosition($historyPosition, anchor: .top)
            .padding(.trailing, recordsByDate.isEmpty ? 0 : 38)

            if !recordsByDate.isEmpty {
                ScrollIndicator(dates: recordsByDate.map(\.id), historyPosition: $historyPosition)
                    .padding(.trailing, 8)
            }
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

    private func sectionHeader(record: RecordDate, isExpanded: Bool) -> some View {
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
    }

    private func recordRow(history: HistoryRecord, isSelected: Bool) -> some View {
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

    struct RecordDate: Identifiable, Hashable {
        var id: Date { date }

        let date: Date
        let historyRecord: [HistoryRecord]
    }

    private func deleteAllRecords() {
        Task {
            for record in recordsByDate.map(\.historyRecord).flatMap({ $0 }) {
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

private struct ScrollIndicator: View {

    let dates: [Date]
    @Binding var historyPosition: ScrollPosition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false
    @State private var isPickerOpen = false
    @GestureState private var isScrubbing = false

    private var visibleDate: Date? {
        historyPosition.viewID(type: Date.self)
    }

    private var activeDate: Date? {
        visibleDate.flatMap { dates.contains($0) ? $0 : nil } ?? dates.first
    }

    private var showsDatePicker: Bool {
        isHovering || isPickerOpen || isScrubbing
    }

    var body: some View {
        HStack(spacing: 0) {
            datePicker
                .padding(.trailing, 6)
                .frame(width: showsDatePicker ? 154 : 0, alignment: .trailing)
                .clipped()
                .opacity(showsDatePicker ? 1 : 0)
                .allowsHitTesting(showsDatePicker)
                .accessibilityHidden(!showsDatePicker)

            VStack(spacing: 4) {
                Button {
                    isPickerOpen.toggle()
                } label: {
                    Image(systemName: "calendar")
                        .frame(width: 28, height: 26)
                }
                .buttonStyle(.plain)
                .help("Jump to a history date")
                .accessibilityLabel("Jump to a history date")

                GeometryReader { geometry in
                    let height = max(1, geometry.size.height - 8)
                    let tickCount = min(dates.count, max(1, Int(height / 6)))
                    let activeIndex = activeDate.flatMap { dates.firstIndex(of: $0) } ?? 0
                    let progress = CGFloat(activeIndex) / CGFloat(max(1, dates.count - 1))

                    ZStack {
                        ForEach(0..<tickCount, id: \.self) { index in
                            Capsule()
                                .fill(.secondary.opacity(0.45))
                                .frame(width: 6, height: 2)
                                .position(
                                    x: geometry.size.width / 2,
                                    y: 4 + height * CGFloat(index) / CGFloat(max(1, tickCount - 1))
                                )
                        }

                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: 14, height: 2)
                            .position(x: geometry.size.width / 2, y: 4 + height * progress)
                    }
                    .contentShape(.rect)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isScrubbing) { _, state, _ in state = true }
                            .onChanged { value in
                                let fraction = min(1, max(0, (value.location.y - 4) / height))
                                let index = Int((fraction * CGFloat(dates.count - 1)).rounded())
                                guard dates.indices.contains(index), visibleDate != dates[index] else { return }
                                historyPosition.scrollTo(id: dates[index], anchor: .top)
                            }
                    )
                    .accessibilityHidden(true)
                }
                .frame(width: 28)
            }
            .padding(.bottom, 5)
            .background(.regularMaterial, in: .rect(cornerRadius: 10))
            .frame(height: 220)
        }
        .padding(.leading, 4)
        .contentShape(.rect)
        .animation(reduceMotion ? nil : .spring(duration: 0.34, bounce: 0.12), value: showsDatePicker)
        .onHover { hovering in
            isHovering = hovering
        }
        .onExitCommand { isPickerOpen = false }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// Keeps every available day reachable even when the rail has sampled ticks.
    private var datePicker: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(dates, id: \.self) { date in
                        Button {
                            withAnimation(reduceMotion ? nil : .smooth) {
                                historyPosition.scrollTo(id: date, anchor: .top)
                            }
                        } label: {
                            Text(date, format: .dateTime.month(.abbreviated).day().year())
                                .font(.callout)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(
                                    activeDate == date ? Color.accentColor.opacity(0.18) : .clear,
                                    in: .rect(cornerRadius: 5)
                                )
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(activeDate == date ? .isSelected : [])
                        .id(date)
                    }
                }
                .padding(5)
            }
            .frame(width: 148, height: 220)
            .background(.regularMaterial, in: .rect(cornerRadius: 10))
            .onChange(of: showsDatePicker) {
                if showsDatePicker, let activeDate {
                    proxy.scrollTo(activeDate, anchor: .center)
                }
            }
            .onChange(of: visibleDate) {
                if isScrubbing, let activeDate {
                    proxy.scrollTo(activeDate, anchor: .center)
                }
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
