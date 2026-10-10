//
//  PasswordPromptView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

enum PromptTheme {
    static let surface = Color(white: 0.89)       // same as your toolbar
    static let field   = Color(white: 0.84)       // same as your address bar
    static let text    = Color(white: 0.12)
    static let subtext = Color(white: 0.12).opacity(0.55)
    static let accent  = Color.red                // whatever your Save/primary color is
}

struct PromptButtonStyle: ButtonStyle {
    var isPrimary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isPrimary ? .white : PromptTheme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Capsule().fill(isPrimary ? PromptTheme.accent : PromptTheme.field))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct PasswordPromptView: View {

    @Bindable var passwordManager: PasswordManager

    var body: some View {
        if let passwordPrompt = passwordManager.passwordPrompt {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(PromptTheme.subtext)
                    Text("Save Password?")
                        .font(.system(size: 13, weight: .semibold))
                }

                VStack(spacing: 8) {
                    PasswordPromptTextField(placeholder: "Host", isDisabled: true, text: Binding(
                        get: { passwordPrompt.host },
                        set: { passwordManager.passwordPrompt?.host = $0 }
                    ))
                    PasswordPromptTextField(placeholder: "Username", text: Binding(
                        get: { passwordPrompt.username ?? "" },
                        set: { passwordManager.passwordPrompt?.username = $0 }
                    ))
                    PasswordPromptTextField(placeholder: "Password", isPassword: true, text: Binding(
                        get: { passwordPrompt.protectedPassword },
                        set: { passwordManager.passwordPrompt?.protectedPassword = $0 }
                    ))
                }

                HStack(spacing: 8) {
                    Spacer()
                    Button("Not Now") { withAnimation(.spring) { passwordManager.passwordPrompt = nil } }
                        .buttonStyle(PromptButtonStyle())
                    Button("Save") { passwordManager.savePassword() }
                        .buttonStyle(PromptButtonStyle(isPrimary: true))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(14)
            .frame(width: 300)
            .foregroundStyle(PromptTheme.text)
            .background(PromptTheme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.black.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
            .padding(.top, 8)
            .padding(.trailing, 8)
            .transition(.opacity)
        }
    }
}

private struct PasswordPromptTextField: View {

    let placeholder: String
    var isPassword = false
    var isDisabled = false
    @Binding var text: String

    @State private var isEditing = false
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            fieldStack
                .textFieldStyle(.plain)
                .onSubmit { stopEditing() }

            if isEditing {
                Button(action: stopEditing) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(.primary.opacity(isEditing ? 0.12 : 0.07))
        }
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onTapGesture {
            guard !isDisabled, !isEditing else { return }
            isEditing = true
            isFocused = true
        }
        .onChange(of: isFocused) { _, focused in
            if !focused { isEditing = false }
        }
        .animation(.easeOut(duration: 0.15), value: isEditing)
    }

    /// Plain text field is the one that gets focus. For passwords, a
    /// SecureField sits on top of it while idle and shows the dots.
    private var fieldStack: some View {
        ZStack(alignment: .leading) {
            TextField(placeholder, text: $text)
                .focused($isFocused)
                .focusEffectDisabled()
                .allowsHitTesting(isEditing)
                .opacity(isPassword && !isEditing ? 0 : 1)
                .accessibilityHidden(isPassword && !isEditing)

            if isPassword {
                SecureField(placeholder, text: $text)
                    .allowsHitTesting(false)
                    .opacity(isEditing ? 0 : 1)
                    .accessibilityHidden(isEditing)
            }
        }
    }

    private func stopEditing() {
        isFocused = false
        isEditing = false
    }
}
