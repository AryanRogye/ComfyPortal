//
//  SavePhotosUI.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/7/26.
//

import PhotosUI
import SwiftUI

struct SavePhotosUI: View {

  let imageToSave: UIImage
  @Binding var error: String?
  @Binding var showError: Bool

  /// Optional: let the parent know when this whole flow is done (success or dismiss)
  var onFinished: () -> Void

  @State private var state: SaveState = .preview
  @State private var saveRequested = false
  @State private var hasFinished = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  enum SaveState: Equatable {
    case preview
    case saving
    case success
    case failed(String)
  }

  var body: some View {
    ZStack {
      Color.black.opacity(0.5)
        .ignoresSafeArea()
        .onTapGesture {
          if state != .saving { dismiss() }
        }

      GeometryReader { geometry in
        ScrollView {
          VStack(spacing: 16) {
            switch state {
            case .preview:
              Text("Save Photo?")
                .font(.headline)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)

              Image(uiImage: imageToSave)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: max(100, geometry.size.height * 0.45))
                .background(.black.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Photo to save")

              Text("Add this image to your photo library.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)

              VStack(spacing: 8) {
                Button(action: confirmSave) {
                  Label("Save to Photos", systemImage: "square.and.arrow.down")
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)

                Button("Cancel", role: .cancel, action: dismiss)
                  .frame(maxWidth: .infinity, minHeight: 44)
                  .foregroundStyle(.white)
              }

            case .saving:
              ProgressView()
                .controlSize(.large)
                .tint(.white)
              Text("Saving Photo…")
                .foregroundStyle(.white)
                .font(.headline)

            case .success:
              Image(systemName: "checkmark.circle.fill")
                .resizable()
                .frame(width: 48, height: 48)
                .foregroundStyle(.green)
                .transition(.scale.combined(with: .opacity))
              Text("Saved!")
                .foregroundStyle(.white)
                .font(.headline)

            case .failed(let message):
              Image(systemName: "xmark.circle.fill")
                .resizable()
                .frame(width: 48, height: 48)
                .foregroundStyle(.red)
                .transition(.scale.combined(with: .opacity))
              Text(message)
                .foregroundStyle(.white)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

              Button("Dismiss") {
                dismiss()
              }
              .buttonStyle(.borderedProminent)
              .padding(.top, 8)
            }
          }
          .lineLimit(3)
          .minimumScaleFactor(0.8)
          .padding(24)
          .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
          .frame(maxWidth: 440)
          .frame(maxWidth: .infinity)
          .padding(24)
          .frame(minHeight: geometry.size.height)
          .animation(
            reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: state)
        }
        .scrollBounceBehavior(.basedOnSize)
      }
    }
    .task(id: saveRequested) {
      guard saveRequested else { return }
      await requestAndSave()
    }
  }

  // MARK: - Permission + Save Flow

  private func confirmSave() {
    guard state == .preview else { return }
    state = .saving
    saveRequested = true
  }

  private func requestAndSave() async {
    let status = await currentAuthorizationStatus()

    switch status {
    case .authorized, .limited:
      await save()

    case .notDetermined:
      let newStatus = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
      if newStatus == .authorized || newStatus == .limited {
        await save()
      } else {
        fail("Photo access was denied. Enable it in Settings to save images.")
      }

    case .denied, .restricted:
      fail("Photo access is denied. Enable it in Settings to save images.")

    @unknown default:
      fail("Unable to determine photo library access.")
    }
  }

  private func currentAuthorizationStatus() async -> PHAuthorizationStatus {
    PHPhotoLibrary.authorizationStatus(for: .addOnly)
  }

  private func save() async {
    do {
      try await PHPhotoLibrary.shared().performChanges {
        PHAssetChangeRequest.creationRequestForAsset(from: imageToSave)
      }
      await MainActor.run {
        state = .success
      }
      // Auto-dismiss shortly after success
      do {
        try await Task.sleep(for: .seconds(1.2))
      } catch {
        return
      }
      await MainActor.run {
        dismiss()
      }
    } catch {
      fail("Error saving image: \(error.localizedDescription)")
    }
  }

  @MainActor
  private func fail(_ message: String) {
    state = .failed(message)
    self.error = message
    self.showError = true
  }

  @MainActor
  private func dismiss() {
    guard !hasFinished else { return }
    hasFinished = true
    onFinished()
  }
}
