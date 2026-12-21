//
//  WKNavigationAction.isGet.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/21/26.
//

import WebKit

extension WKNavigationAction {
    var isGet: Bool {
        return self.request.httpMethod == "GET"
    }
    var isOtherType: Bool {
        self.navigationType == .other
    }
}
