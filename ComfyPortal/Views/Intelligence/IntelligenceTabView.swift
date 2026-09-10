//
//  IntelligenceTabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI

struct IntelligenceTabView: View {

    @Binding var selectedTool: LabTool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LabTool.allCases) { tool in
                    toolChip(tool)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(Color(.secondarySystemBackground))
    }

    @ViewBuilder
    private func toolChip(_ tool: LabTool) -> some View {
        Button {
            selectedTool = tool
        } label: {
            Label(tool.rawValue, systemImage: tool.symbol)
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(selectedTool == tool ? Color.accentColor : Color(.tertiarySystemBackground))
                )
                .foregroundStyle(selectedTool == tool ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}
