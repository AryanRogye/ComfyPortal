//
//  CodexService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/20/26.
//

import Foundation

nonisolated private struct CodexPayload: Decodable, Sendable {
    nonisolated struct Message: Decodable, Sendable {
        let question: String
        let answer: String
    }
}

private enum CodexError: LocalizedError {
    case notInstalled,
         launchFailed(String),
         failed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled: "Codex CLI was not found on this Mac. Install it or choose Apple Foundation Models."
        case .launchFailed(let detail): "Could not start Codex CLI: \(detail)"
        case .failed(let detail): "Codex CLI could not complete this request. \(detail)"
        }
    }
}


@Observable
@MainActor
final class CodexService {

    private(set) var sessions: [CodexSession] = []

    init() {
        sessions.append(.init())
    }

    nonisolated public static func findExecutable() -> URL? {
        let fileManager = FileManager.default
        let pathDirectories = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)

//        /Users/aryanrogye/.nvm/versions/node/v20.17.0/bin/codex
        let nodeRoot = fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".nvm/versions/node")
        let nodeDirectories = ((try? fileManager.contentsOfDirectory(atPath: nodeRoot.path)) ?? [])
            .map { nodeRoot.appendingPathComponent($0).appendingPathComponent("bin").path }
        for directory in pathDirectories + ["/opt/homebrew/bin", "/usr/local/bin"] + nodeDirectories {
            let path = URL(fileURLWithPath: directory).appendingPathComponent("codex")
            if fileManager.isExecutableFile(atPath: path.path) { return path }
        }
        return nil
    }
}

struct CodexChat {
    let id = UUID()
    let userMessage: String
    let codexMessage: String
}

@Observable
@MainActor
class CodexSession {
    private(set) var sessionID: String?
    private(set) var chats: [CodexChat] = []

    init() {}

    private struct CodexEvent: Decodable {
        let type: String
        let thread_id: String?
    }

    public func send(_ message: String) throws {
        let process = Process()
        process.executableURL = CodexService.findExecutable()
        var environment = ProcessInfo.processInfo.environment

        if let executable = process.executableURL {
            let binDirectory = executable.deletingLastPathComponent().path

            environment["PATH"] = [
                binDirectory,
                "/opt/homebrew/bin",
                "/usr/local/bin",
                environment["PATH"] ?? "/usr/bin:/bin"
            ].joined(separator: ":")
        }

        process.environment = environment

        print("Sending Message: \(message)")

        if let sessionID {
            process.arguments = [
                "exec", "resume",
                "--json",
                "-m", "gpt-5.6-luna",
                sessionID,
                message
            ]
        } else {
            process.arguments = [
                "exec",
                "--json",
                "--skip-git-repo-check",
                "-m", "gpt-5.6-luna",
                message
            ]
        }

        print("Creating Pipe")

        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors

        try process.run()

        print("Running Process")

        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        let errorMessage = String(decoding: errorData, as: UTF8.self)

        print("Exit status:", process.terminationStatus)
        print("Codex stderr:", errorMessage)
        print("Codex stdout:", String(decoding: data, as: UTF8.self))

        guard process.terminationStatus == 0 else {
            print("Terminated Process: \(process.terminationStatus)")
            throw CodexError.failed("Process exited with status \(process.terminationStatus)")
        }

        let raw = String(decoding: data, as: UTF8.self)

        print("Got Raw: \(raw)")

        for line in raw.split(separator: "\n") {
            guard let eventData = line.data(using: .utf8),
                  let event = try? JSONDecoder().decode(CodexEvent.self, from: eventData)
                    else {
                continue
            }

            if event.type == "thread.started",
               let id = event.thread_id {
                self.sessionID = id
                print("Codex session:", id)
            }
        }

        print("Appending chat: \(message): \(raw)")
        chats.append(.init(userMessage: message, codexMessage: raw))
    }
}
