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

    var website: String {
        switch self {
        case .openai:
            "https://chatgpt.com/"
        }
    }
}
