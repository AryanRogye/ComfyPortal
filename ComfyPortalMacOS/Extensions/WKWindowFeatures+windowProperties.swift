//
//  WKWindowFeatures+windowProperties.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/21/26.
//

import WebKit

extension WKWindowFeatures {
    var widthIsNil: Bool {
        self.width == nil
    }
    var heightIsNil: Bool {
        self.height == nil
    }
    var xIsNil: Bool {
        self.x == nil
    }
    var yIsNil: Bool {
        self.y == nil
    }
    var allowsResizingValue: Bool? {
        self.allowsResizing?.boolValue
    }
}
