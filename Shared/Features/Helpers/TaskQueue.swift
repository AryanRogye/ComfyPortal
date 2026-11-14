//
//  TaskQueue.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/13/26.
//

@MainActor
final class TaskQueue {
    private var previousTask: Task<Void, Never>?

    func enqueue(
        _ operation: @escaping @MainActor @Sendable () async -> Void
    ) {
        let previous = previousTask

        previousTask = Task { @MainActor in
            await previous?.value
            await operation()
        }
    }
}
