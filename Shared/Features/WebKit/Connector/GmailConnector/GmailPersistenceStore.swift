//
//  GmailPersistenceStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 1/1/27.
//

import WebKit

enum GmailPersistenceStore {
    static let dataStore = WKWebsiteDataStore(
        forIdentifier: UUID(uuid: (
            0xA8, 0x2D, 0x4B, 0x61,
            0x7C, 0x93, 0x4E, 0x20,
            0x9F, 0x15, 0x3B, 0x6D,
            0x8A, 0x02, 0xC7, 0x41
        ))
    )
}
