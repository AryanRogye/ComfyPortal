//
//  SettingsStepper.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/30/26.
//

import SwiftUI

/// A minus button, the number, and a plus button in one rounded box.
/// Hold a button down to keep changing the number.
///
/// Example: `SettingsStepper(title: "Retry Delay", value: $retryDelay, range: 1...30, unit: "s")`
struct SettingsStepper: View {

    /// Not shown on screen. VoiceOver reads it out.
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    var unit: String = ""

    var body: some View {
        HStack(spacing: 0) {
            stepButton("minus", by: -1)

            Divider()

            Text("\(value)\(unit)")
                .font(.system(size: 13, weight: .medium))
                /// Keeps every digit the same width so the number doesn't wiggle.
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
                .frame(width: 48)

            Divider()

            stepButton("plus", by: 1)
        }
        .frame(height: 28)
        .background(.quaternary.opacity(0.5))
        .clipShape(.rect(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.primary.opacity(0.1))
        }
        .animation(.snappy(duration: 0.2), value: value)
        /// VoiceOver treats the whole thing as one control, like the built-in Stepper.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(value)\(unit)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: change(by: 1)
            case .decrement: change(by: -1)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ symbol: String, by amount: Int) -> some View {
        Button {
            change(by: amount)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 32, height: 28)
                /// Makes the whole box clickable, not just the icon.
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .buttonRepeatBehavior(.enabled)
        .disabled(!range.contains(value + amount))
    }

    /// Changes the number, but never goes past the ends of the range.
    private func change(by amount: Int) {
        value = min(max(value + amount, range.lowerBound), range.upperBound)
    }
}

#Preview {
    @Previewable @State var delay = 5

    SettingsStepper(title: "Retry Delay", value: $delay, range: 1...30, unit: "s")
        .padding(40)
}
