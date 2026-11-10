//
//  UserNote.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

import Foundation

public final class UserNote: Identifiable {
    let name: String
    let url: URL
    let flashcardUrl: URL
    var content: String
    var flashcards: [FlashCard]
    var flashcardsWereRead = true

    public var id: URL {
        url
    }

    init(name: String, url: URL, flashcardUrl: URL, content: String, flashcards: [FlashCard] = []) {
        self.name = name
        self.url = url
        self.flashcardUrl = flashcardUrl
        self.content = content
        self.flashcards = flashcards
    }

}
