//
//  NotesViewModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import Foundation

@Observable
@MainActor
final class NotesViewModel {
    var isSaving: Bool = false
    var notesController: NotesController?
}
