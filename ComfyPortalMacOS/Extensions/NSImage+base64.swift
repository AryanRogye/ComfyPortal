//
//  NSImage+base64.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import AppKit

extension NSImage {
    var base64: String? {
        guard let tiff = tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:])
                else { return nil }
        
        return png.base64EncodedString()
    }
}
