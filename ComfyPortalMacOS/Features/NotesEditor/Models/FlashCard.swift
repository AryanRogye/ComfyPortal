//
//  FlashCard.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

import Foundation

struct FlashCard: Codable {
    var name: String
    var cards: [FlashCardContent]
}

struct FlashcardFile: Codable {
    var flashcards: [FlashCard]
}

struct FlashCardContent: Codable {
    var question: String
    var answer: String
}
