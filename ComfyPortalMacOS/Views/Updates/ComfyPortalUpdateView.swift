//
//  ComfyPortalUpdateView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import Sparkle

struct ComfyPortalUpdateView: View {

    @Bindable var updateController: UpdateController

    var body: some View {
        ZStack {
            VStack {
                Spacer()
                HStack{
                    Spacer()

                    UpdateBar(updaterVM: updateController.updaterVM)
                }
                .padding()
            }
        }
    }
}

private struct UpdateBar: View {
    @Bindable var updaterVM: UpdaterViewModel
    @State private var showUpdatePopover = false

#if DEBUG
    let useDebugPhase = false
#endif

    var phase: UpdaterViewModel.Phase {
#if DEBUG
        useDebugPhase ? .updateFound(appcast: SUAppcastItem.empty()) : updaterVM.phase
//        useDebugPhase ? .permissionRequest : updaterVM.phase
//        useDebugPhase ? .downloading(progress: UInt64(50), total: 100) : updaterVM.phase
//        useDebugPhase ? .extracting(progress: 50) : updaterVM.phase
//        useDebugPhase ? .installing : updaterVM.phase
//        useDebugPhase ? .noUpdate(message: "No Update") : updaterVM.phase
//        useDebugPhase ? .error(message: "Error") : updaterVM.phase
#else
        return updaterVM.phase
#endif
    }

    /// The bar is hidden while idle and during user-initiated checks (those show in Settings).
    private var isShowingBanner: Bool {
        phase != .idle && phase != .checkingUserInitiated
    }

    /// Slides the banner up from the bottom when it first appears and back down when it goes away.
    /// Only animates on show/hide, so progress updates and phase-to-phase changes don't slide.
    var body: some View {
        ZStack {
            if isShowingBanner {
                bannerForCurrentPhase
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.2), value: isShowingBanner)
    }

    @ViewBuilder
    private var bannerForCurrentPhase: some View {
        switch phase {

        case .idle:
            EmptyView()

        case .permissionRequest:
            BannerRow(width: 300) {
                PermissionRow(updaterVM: updaterVM)
            }

        case .checkingUserInitiated:
            /// Will See in Settings
            EmptyView()

        case .updateFound(let appcast):
            Button {
                showUpdatePopover.toggle()
            } label: {
                BannerRow {
                    Text("New Update Found")
                    Spacer()
                    Text(appcast.displayVersionString)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showUpdatePopover, arrowEdge: .bottom) {
                UpdateDetailPopover(
                    updaterVM: updaterVM,
                    appcast: appcast,
                    onClose: { showUpdatePopover = false }
                )
            }

        case .downloading(let progress, let total):
            BannerRow {
                UpdateRing(
                    progress: total.flatMap { $0 > 0 ? Double(progress) / Double($0) : nil }
                )
                Text("Downloading")
                Spacer()
            }

        case .extracting(let progress):
            BannerRow {
                if let progress {
                    UpdateRing(progress: progress)
                } else {
                    UpdateRing(progress: nil)
                }
                Text("Extracting")
                Spacer()
            }

        case .installing:
            BannerRow {
                HStack {
                    CustomProgressView(color: Color(hex: "#022C22")!, size: 12)
                    Text("Installing…")
                    Spacer()
                }
            }

        case .noUpdate(let msg):
            BannerRow {
                HStack {
                    Text(msg)
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Spacer()
                    Button("OK") { updaterVM.resetUpdateUI() }
                        .controlSize(.small)
                }
            }

        case .error(let msg):
            BannerRow {
                HStack {
                    Text("Update Error: \(msg)")
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    Spacer()
                    Button("OK") { updaterVM.resetUpdateUI() }
                        .controlSize(.small)
                }
            }
        }
    }
}

/// A spinning indicator like `ProgressView()`, but drawn in any color.
/// The spokes fade behind a bright "head" spoke that steps around the circle,
/// like the system spinner.
///
/// Example:
/// ```swift
/// CustomProgressView(color: Color(hex: "#022C22")!, size: 12)
/// ```
struct CustomProgressView: View {
    var color: Color = .primary
    var size: CGFloat = 16
    var spokeCount: Int = 8
    /// Seconds between each step. One full turn takes `stepInterval * spokeCount`.
    var stepInterval: TimeInterval = 0.1

    var body: some View {
        TimelineView(.periodic(from: .now, by: stepInterval)) { context in
            let headIndex = Int(context.date.timeIntervalSinceReferenceDate / stepInterval) % spokeCount

            ZStack {
                ForEach(0..<spokeCount, id: \.self) { index in
                    // How many steps this spoke is behind the head (0 = the head itself).
                    let stepsBehindHead = (headIndex - index + spokeCount) % spokeCount

                    Capsule()
                        .fill(color)
                        .frame(width: max(1, size * 0.11), height: size * 0.28)
                        .offset(y: -size * 0.33)
                        .rotationEffect(.degrees(Double(index) / Double(spokeCount) * 360))
                        .opacity(1 - Double(stepsBehindHead) / Double(spokeCount) * 0.8)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Loading")
    }
}

struct UpdateRing: View {
    let progress: Double?   // nil = indeterminate

    @State private var spin = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color(hex: "#022C22")!.opacity(0.2), lineWidth: 4)

            if let p = progress {
                Circle()
                    .trim(from: 0, to: max(0, min(1, p)))
                    .stroke(Color(hex: "#022C22")!, style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.15), value: p)
            } else {
                Circle()
                    .trim(from: 0.15, to: 0.55)
                    .stroke(Color(hex: "#022C22")!, style: .init(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .onAppear { spin = true }
                    .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spin)
            }
        }
        .frame(width: 15, height: 15)
    }
}
private struct BannerRow<Content: View>: View {

    var width: CGFloat = 220
    @ViewBuilder var content: Content

    var cornerRadius: CGFloat {
        24
    }

    var body: some View {
        HStack {
            content
        }
        .font(.system(size: 12, weight: .bold, design: .default))
        .foregroundStyle(Color(hex: "#022C22")!)
        .frame(width: width, height: 30)
        .padding(.horizontal, 8)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius,
                bottomLeadingRadius: cornerRadius,
                bottomTrailingRadius: cornerRadius,
                topTrailingRadius: cornerRadius
            )
            .fill(Color(hex: "#10B981")!)
        }
    }
}

private struct PermissionRow: View {
    @Bindable var updaterVM: UpdaterViewModel
    @State private var checkForUpdatesAutomatically = false

    var body: some View {
        HStack(alignment: .center) {
            Toggle("Check For Updates Automatically", isOn: $checkForUpdatesAutomatically)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .toggleStyle(.checkbox)

            Spacer()

            Button {
                updaterVM.completePermission(automaticUpdateChecks: checkForUpdatesAutomatically)
            } label: {
                Text("Submit")
            }
        }
        .padding(8)
    }
}

#Preview {
    ComfyPortalUpdateView(updateController: UpdateController())
}
