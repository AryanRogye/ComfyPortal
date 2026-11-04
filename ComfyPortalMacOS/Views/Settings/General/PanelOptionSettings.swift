//
//  PanelOptionSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct PanelOptionSettings: View {

    @Default(.enableLLMProvider)
    private var enableLLMProvider

    @Default(.llmProvider)
    private var llmProvider

    var body: some View {
        GeneralSettingsOption(header: "Panel Options") {
            HStack {
                Text("Enable LLM Panel")
                    .font(.system(size: 13, weight: .medium))
                Spacer()

                Toggle("", isOn: $enableLLMProvider)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            if enableLLMProvider {
                Picker("LLM Provider", selection: $llmProvider) {
                    Text("None")
                        .tag(nil as LLMProviderModel?)

                    ForEach(LLMProviderModel.allCases, id: \.self) { provider in
                        Text(provider.rawValue)
                            .tag(provider as LLMProviderModel?)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .disabled(!enableLLMProvider)
            }
        }
    }
}
