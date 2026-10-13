//
//  ComfyTextField.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import SwiftUI
import WebKit

/// AppKit-backed single-line text field for places where SwiftUI focus is flaky.
///
/// SwiftUI still owns the text and focus bindings. AppKit only owns the actual
/// first-responder event stream so begin editing, text changes, and return key
/// submit are delivered through `NSTextFieldDelegate`.
///
/// Example:
///     `TopBar` binds `isFocused` to this field, and `onFocusChange(true)` opens
///     the search overlay as soon as AppKit begins editing.
struct ComfyTextField: NSViewRepresentable {
    
    var placeholder: String
    @Binding var text: String
    @Binding var isFocused: Bool
    var placeholderColor: NSColor = .placeholderTextColor
    var textColor: NSColor = .black
    var selectAllOnFocus: Bool = false
    var onSubmit: () -> Void
    var onMoveSelection: (Int) -> Void = { _ in }
    var onEscape: () -> Void = {}
    var onFocusRequest: () -> Void = {}
    var onFocusChange: (Bool) -> Void
    var onTextChange: (String) -> Void
}

// MARK: - Build Coordinator
extension ComfyTextField {
    
    func makeCoordinator() -> Coordinator {
        Coordinator(
            text: $text,
            isFocused: $isFocused,
            selectAllOnFocus: selectAllOnFocus,
            onSubmit: onSubmit,
            onMoveSelection: onMoveSelection,
            onEscape: onEscape,
            onFocusRequest: onFocusRequest,
            onFocusChange: onFocusChange,
            onTextChange: onTextChange
        )
    }
}

// MARK: - Build AppKit View
extension ComfyTextField {
    
    func makeNSView(context: Context) -> NSTextField {
        let textField = FocusReportingTextField()
        textField.delegate = context.coordinator
        textField.target = context.coordinator
        textField.action = #selector(Coordinator.submit(_:))
        textField.onMouseDown = {
            context.coordinator.requestFocus()
        }
        textField.onBecomeFirstResponder = { [weak coordinator = context.coordinator] in
            coordinator?.requestFocus()
        }
        textField.onWindowAttachment = { [weak coordinator = context.coordinator] textField in
            guard let coordinator else { return }
            coordinator.syncFocus(
                for: textField,
                shouldFocus: coordinator.isFocused.wrappedValue
            )
        }
        textField.stringValue = text
        textField.font = .systemFont(ofSize: NSFont.systemFontSize)
        applyColors(to: textField)
        textField.isBordered = false
        textField.isBezeled = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.lineBreakMode = .byTruncatingTail
        textField.cell?.usesSingleLineMode = true
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        
        return textField
    }
}

// MARK: - Sync AppKit State
extension ComfyTextField {
    
    func updateNSView(_ nsView: NSTextField, context: Context) {
        context.coordinator.text = $text
        context.coordinator.isFocused = $isFocused
        context.coordinator.selectAllOnFocus = selectAllOnFocus
        context.coordinator.onSubmit = onSubmit
        context.coordinator.onMoveSelection = onMoveSelection
        context.coordinator.onEscape = onEscape
        context.coordinator.onFocusRequest = onFocusRequest
        context.coordinator.onFocusChange = onFocusChange
        context.coordinator.onTextChange = onTextChange
        
        if let textField = nsView as? FocusReportingTextField {
            textField.onMouseDown = {
                context.coordinator.requestFocus()
            }
            textField.onBecomeFirstResponder = { [weak coordinator = context.coordinator] in
                coordinator?.requestFocus()
            }
        }
        
        applyColors(to: nsView)
        
        if nsView.stringValue != text {
            if nsView.currentEditor() == nil {
                context.coordinator.resetSelectAllForNewValue()
            }
            nsView.stringValue = text
        }
        
        context.coordinator.syncFocus(
            for: nsView,
            shouldFocus: isFocused
        )
    }

    private func applyColors(to textField: NSTextField) {
        textField.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [
                .foregroundColor: placeholderColor,
                .font: textField.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
            ]
        )
        textField.textColor = textColor
        textField.currentEditor()?.textColor = textColor
    }
}

// MARK: - Coordinate Text Editing
extension ComfyTextField {
    
    final class Coordinator: NSObject {
        var text: Binding<String>
        var isFocused: Binding<Bool>
        var selectAllOnFocus: Bool
        var onSubmit: () -> Void
        var onMoveSelection: (Int) -> Void
        var onEscape: () -> Void
        var onFocusRequest: () -> Void
        var onFocusChange: (Bool) -> Void
        var onTextChange: (String) -> Void

        private var savedSelection: NSRange?
        private var pendingFocusState: Bool?
        private var latestFocusRequestTime: TimeInterval = 0
        private var selectedAllForCurrentValue = false
        
        init(
            text: Binding<String>,
            isFocused: Binding<Bool>,
            selectAllOnFocus: Bool,
            onSubmit: @escaping () -> Void,
            onMoveSelection: @escaping (Int) -> Void,
            onEscape: @escaping () -> Void,
            onFocusRequest: @escaping () -> Void,
            onFocusChange: @escaping (Bool) -> Void,
            onTextChange: @escaping (String) -> Void
        ) {
            self.text = text
            self.isFocused = isFocused
            self.selectAllOnFocus = selectAllOnFocus
            self.onSubmit = onSubmit
            self.onMoveSelection = onMoveSelection
            self.onEscape = onEscape
            self.onFocusRequest = onFocusRequest
            self.onFocusChange = onFocusChange
            self.onTextChange = onTextChange
        }

        func resetSelectAllForNewValue() {
            selectedAllForCurrentValue = false
        }
    }
}

// MARK: - Sync First Responder
extension ComfyTextField.Coordinator {
    
    /// Applies SwiftUI focus state to the underlying AppKit text field.
    ///
    /// This runs after `updateNSView` returns because ending AppKit text editing
    /// synchronously during a SwiftUI update can trigger thread-priority
    /// inversion warnings.
    ///
    /// Example:
    ///     Setting `isFocused = false` after opening a search result schedules
    ///     the text field to resign first responder on the next main run-loop
    ///     turn instead of inside `updateNSView`.
    func syncFocus(
        for textField: NSTextField,
        shouldFocus: Bool,
        restoringSelection: NSRange? = nil
    ) {
        guard pendingFocusState != shouldFocus else { return }

        pendingFocusState = shouldFocus
        if shouldFocus {
            latestFocusRequestTime = ProcessInfo.processInfo.systemUptime
        }

        DispatchQueue.main.async { [weak self, weak textField] in
            guard let self, let textField else { return }
            self.pendingFocusState = nil

            guard
                self.isFocused.wrappedValue == shouldFocus,
                let window = unsafe textField.window
                    else { return }

            let firstResponder = window.firstResponder
            let fieldAlreadyFocused =
            firstResponder === textField ||
            (firstResponder as? NSTextView)?.delegate === textField

            if shouldFocus {
                guard !fieldAlreadyFocused else { return }
                window.makeFirstResponder(textField)

                // Programmatic focus select-alls; put the caret back instead.
                if let restoringSelection, let editor = textField.currentEditor() {
                    let len = (editor.string as NSString).length
                    let loc = min(restoringSelection.location, len)
                    let length = min(restoringSelection.length, len - loc)
                    editor.selectedRange = NSRange(location: loc, length: length)
                }
                return
            }

            if fieldAlreadyFocused {
                window.makeFirstResponder(nil)
            }
        }
    }
}

// MARK: - Handle Editing
extension ComfyTextField.Coordinator: NSTextFieldDelegate {
    
    /// Reports the reliable AppKit "started editing" event back to SwiftUI.
    ///
    /// Example:
    ///     The omnibar opens suggestions here instead of waiting for SwiftUI's
    ///     `.focused(...)` modifier to notice the focus transition.
    func controlTextDidBeginEditing(_ notification: Notification) {
        isFocused.wrappedValue = true
        onFocusChange(true)
        
        if selectAllOnFocus && !selectedAllForCurrentValue {
            selectAllText(from: notification)
            selectedAllForCurrentValue = true
        }
    }
    
    /// Keeps the SwiftUI binding current as AppKit edits the field.
    ///
    /// Example:
    ///     Typing "github" updates `search`, then `TopBar` asks the suggestion
    ///     provider for matching open tabs and history rows.
    func controlTextDidChange(_ notification: Notification) {
        guard let textField = notification.object as? NSTextField else { return }
        
        text.wrappedValue = textField.stringValue
        onTextChange(textField.stringValue)
        onFocusRequest()
    }
    
    /// Reports the reliable AppKit "ended editing" event back to SwiftUI.
    ///
    /// Example:
    ///     Clicking outside the field sets `isFocused` false, but overlay
    ///     dismissal can still be controlled separately by the parent view.
    func controlTextDidEndEditing(_ notification: Notification) {
        guard let textField = notification.object as? NSTextField else { return }

        let selection = textField.currentEditor()?.selectedRange   // grab it NOW
        let event = NSApp.currentEvent

        DispatchQueue.main.async { [weak self, weak textField] in
            guard let self, let textField, textField.currentEditor() == nil else { return }

            if self.isFocused.wrappedValue,
               let window = unsafe textField.window,
               let webView = window.firstResponder as? WKWebView,
               !self.isUserFocusTransfer(to: webView, event: event) {
                self.syncFocus(for: textField, shouldFocus: true, restoringSelection: selection)
                return
            }
            self.isFocused.wrappedValue = false
            self.onFocusChange(false)
        }
    }

    private func isUserFocusTransfer(to webView: WKWebView, event: NSEvent?) -> Bool {
        guard let event, event.timestamp >= latestFocusRequestTime else { return false }
        if event.type == .keyDown, event.keyCode == 48 { return true }
        guard event.type == .leftMouseDown,
              event.window === (unsafe webView.window) else { return false }
        return webView.bounds.contains(webView.convert(event.locationInWindow, from: nil))
    }
}

// MARK: - Handle Commands
extension ComfyTextField.Coordinator {

    /// Handles AppKit's action path when Return is pressed without an active editor.
    @objc func submit(_ sender: NSTextField) {
        text.wrappedValue = sender.stringValue
        onSubmit()
    }
    
    /// Reports direct mouse interaction even when editing is already active.
    ///
    /// Example:
    ///     If the overlay was dismissed while the text field stayed first
    ///     responder, clicking the field again reopens the overlay even though
    ///     `controlTextDidBeginEditing` will not fire a second time.
    func requestFocus() {
        isFocused.wrappedValue = true
        onFocusRequest()
    }
    
    /// Converts Return into the caller's submit action.
    ///
    /// Example:
    ///     Pressing Return in the omnibar opens the current search or URL, then
    ///     `TopBar` closes the overlay.
    func control(
        _ control: NSControl,
        textView: NSTextView,
        doCommandBy commandSelector: Selector
    ) -> Bool {
        if commandSelector == #selector(NSResponder.moveDown(_:)) {
            onMoveSelection(1)
            return true
        }
        if commandSelector == #selector(NSResponder.moveUp(_:)) {
            onMoveSelection(-1)
            return true
        }
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            onEscape()
            return true
        }
        guard commandSelector == #selector(NSResponder.insertNewline(_:))
            || commandSelector == #selector(NSResponder.insertLineBreak(_:))
            || commandSelector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) else {
            return false
        }
        
        text.wrappedValue = textView.string
        onSubmit()
        return true
    }
    
    private func selectAllText(from notification: Notification) {
        guard
            let textField = notification.object as? NSTextField,
            let editor = textField.currentEditor()
        else { return }
        
        editor.selectAll(nil)
    }
}

// MARK: - Report Mouse Focus Requests
private final class FocusReportingTextField: NSTextField {
    var onMouseDown: (() -> Void)?
    var onWindowAttachment: ((NSTextField) -> Void)?
    var onBecomeFirstResponder: (() -> Void)?

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { onBecomeFirstResponder?() }
        return accepted
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // The first SwiftUI update can request focus before AppKit attaches us.
        // Retry at attachment without relying on another binding change.
        guard unsafe window != nil else { return }
        onWindowAttachment?(self)
    }
    
    override func mouseDown(with event: NSEvent) {
        onMouseDown?()
        super.mouseDown(with: event)
    }
}

#Preview {
    @Previewable @State var text = "github"
    @Previewable @State var isFocused = false
    
    ComfyTextField(
        placeholder: "Search or enter address",
        text: $text,
        isFocused: $isFocused,
        selectAllOnFocus: true,
        onSubmit: {},
        onFocusRequest: {},
        onFocusChange: { _ in },
        onTextChange: { _ in }
    )
    .frame(width: 320, height: 32)
    .padding()
}
