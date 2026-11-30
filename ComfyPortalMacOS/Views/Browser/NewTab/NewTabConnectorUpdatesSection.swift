//
//  NewTabConnectorUpdatesSection.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI

/// Reserved space for future connector updates (mail, calendar, etc).
/// Only an empty state for now; the final layout is still TBD.
struct NewTabConnectorUpdatesSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Updates")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            HStack(spacing: 10) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 15))
                    .foregroundStyle(.tertiary)

                Text("Updates from your connected apps will show up here.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)
            }
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.primary.opacity(0.08), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
