//
//  PanelOptions.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

enum PanelOptions: String, CaseIterable {
    case notes = "Notes"
    case downloads = "Downloads"
    case taskManager = "Task Manager"
    case llm = "LLM"

    var symbol: String {
        switch self {
        case .notes:
            "note.text"
        case .downloads:
            "arrow.down.circle"
        case .taskManager:
            "chart.bar.xaxis"
        case .llm:
            "sparkles"
        }
    }
}
