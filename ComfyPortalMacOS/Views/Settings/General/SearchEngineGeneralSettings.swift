//
//  SearchEngineGeneralSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct SearchEngineGeneralSettings: View {

    @Default(.searchEngine)
    private var searchEngine

    var body: some View {
        GeneralSettingsOption(header: "Search Engine") {
            Picker("Search Engine:", selection: $searchEngine) {
                ForEach(SearchEngine.allCases, id: \.self) { engine in
                    Text(engine.rawValue).tag(engine)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .onChange(of: searchEngine) {
                postSearchEngineDidChange()
            }
        }
    }
    /// - Tag: settingsView_searchEngineDidChange_ns
    private func postSearchEngineDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.searchEngineDidChange,
            object: self
        )
    }
}
