//
//  PasswordFillSuggestion.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/11/26.
//

import Foundation

struct PasswordFillSuggestion {
    let id = UUID()
    let webViewID: UUID
    let host: String
    let fieldID: String
    let usernameFieldID: String?
    let passwordFieldIDs: [String]
    var rect: CGRect
    let credentials: [UserWebsitePassword]
}
