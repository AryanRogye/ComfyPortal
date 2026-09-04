//
//  TabInfoView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI

struct TabInfoView: View {
    @Bindable var tab: WebViewModel

    private var filteringStatus: String {
        if tab.appliedNetworkFiltering {
            return "Enabled"
        }

        if tab.isCompilingNetworkFiltering {
            return "Compiling"
        }

        return "Disabled"
    }

    var body: some View {
        Form {
            Section("Blocking") {
                LabeledContent("Network Filtering") {
                    Text(filteringStatus)
                        .foregroundStyle(.secondary)
                }

                if let error = tab.networkFilterError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Retry") {
                        tab.retryNetworkFilters()
                    }
                    .disabled(tab.isCompilingNetworkFiltering)
                }
            }
        }
    }
}
