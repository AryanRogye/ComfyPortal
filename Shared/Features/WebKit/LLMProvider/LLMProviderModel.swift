//
//  LLMProviderModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import Foundation
import Defaults

enum LLMProviderModel: String, CaseIterable, Defaults.Serializable {
    case openai = "Open AI"
    case gemini = "Gemini"
    case claude = "Claude"

    var website: String {
        switch self {
        case .openai:
            "https://chatgpt.com/"
        case .gemini:
            "https://gemini.google.com/app"
        case .claude:
            "https://claude.ai/new"
        }
    }
}
