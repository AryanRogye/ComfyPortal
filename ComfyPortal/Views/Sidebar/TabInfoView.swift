//
//  TabInfoView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI

struct TabInfoView: View {
    @Bindable var tab: WebViewModel

    var body: some View {
        Form {
            pageSection
            tabSection
            blockingSection
            configurationSection
        }
        .navigationTitle(tab.pageTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: – Sections

    private var pageSection: some View {
        Section("Page") {
            LabeledContent("Title") {
                Text(tab.pageTitle)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            if let url = tab.currentURL {
                LabeledContent("URL") {
                    Text(url.absoluteString)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .minimumScaleFactor(0.75)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private var tabSection: some View {
        Section("Tab") {
            LabeledContent("Mode") {
                HStack(spacing: 8) {
                    Image(systemName: tab.isPrivate ? "eye.slash" : "eye")

                    Text(tab.isPrivate ? "Private" : "Standard")
                }
                .foregroundStyle(tab.isPrivate ? .purple : .blue)
            }

            LabeledContent("Back History") {
                Text(tab.canGoBack ? "Available" : "Empty")
                    .foregroundStyle(.secondary)
            }

            LabeledContent("Forward History") {
                Text(tab.canGoForward ? "Available" : "Empty")
                    .foregroundStyle(.secondary)
            }

            if tab.isLoading {
                LabeledContent("Progress") {
                    ProgressView(value: tab.estimatedProgress)
                        .frame(width: 120)
                }
            }
        }
        .environment(\.defaultMinListRowHeight, 44)
    }

    private var blockingSection: some View {
        Section("Blocking") {
            LabeledContent("Network Filtering") {
                filteringStatusLabel
            }

            if let error = tab.networkingState.networkFilterError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button("Retry") {
                    tab.retryNetworkFilters()
                }
                .disabled(tab.networkingState.isCompilingNetworkFiltering)
            }

            LabeledContent("Popup Blocking") {
                popupFilteringStatusLabel
            }
            if let error = tab.popupBlockingState.popupBlockingError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .environment(\.defaultMinListRowHeight, 44)
    }

    private var configurationSection: some View {
        Section("Configuration") {
            LabeledContent("Desktop Mode") {
                Text(tab.desktopMode ? "On" : "Off")
                    .foregroundStyle(.secondary)
            }

            if tab.desktopMode, !tab.customUserAgent.isEmpty {
                LabeledContent("User Agent") {
                    Text(tab.customUserAgent)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .minimumScaleFactor(0.75)
                        .textSelection(.enabled)
                }
            }

            LabeledContent("Auto-Retry") {
                Text(tab.autoRetryEnabled ? "On" : "Off")
                    .foregroundStyle(.secondary)
            }

            if tab.autoRetryEnabled {
                LabeledContent("Retry Delay") {
                    Text("\(tab.retryDelay) sec")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: – Filtering Status

    @ViewBuilder
    private var popupFilteringStatusLabel: some View {
        if tab.popupBlockingState.appliedPopupBlocking {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                Text("Enabled")
            }
            .foregroundStyle(.green)
        } else {
            HStack(spacing: 8) {
                Image(systemName: "xmark.circle")
                Text("Disabled")
            }
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var filteringStatusLabel: some View {
        if tab.networkingState.appliedNetworkFiltering {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                Text("Enabled")
            }
            .foregroundStyle(.green)

        } else if tab.networkingState.isCompilingNetworkFiltering {
            HStack(spacing: 8) {
                Image(systemName: "gearshape.2")
                Text("Compiling")
            }
            .foregroundStyle(.orange)

        } else {
            HStack(spacing: 8) {
                Image(systemName: "xmark.circle")
                Text("Disabled")
            }
            .foregroundStyle(.secondary)
        }
    }
}
